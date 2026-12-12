#!/usr/bin/env bash
# The generator benchmarks of plans/backlog/GENERATORS.md §9.2 (merge gate M1) on a
# compiler: scripts/bench/generators.yo holds each workload of §6 as a hand-written
# `Iterator` and as a `gen` block. Both arms are Yo source, built by YO at
# `--optimize 2` with each C compiler of CCS.
#
# The figure is user-space instructions per item, measured as AFA-0 measures
# (scripts/bench-async-chain.sh): each mode runs at N items and again with its
# consumption switched off (BENCH_CONSUME=0, the same setup, zero items: W3, W4 and W5
# build their source in the setup), and the difference is divided by N. A count, not a
# clock, so it is deterministic on a shared machine. `perf stat -e instructions:u`
# (PERF, else `perf` on PATH, else the nix store's), else `valgrind --tool=callgrind`.
#
# "natural" consumes through a generic function the C compiler may inline; "out of
# line" consumes through `Box(Dyn(Iterator(Item := i64)))`. W7 is per creation (create,
# take 3, drop), as in the model. W8 is W5's walk by boxed recursion (GENERATORS.md §4),
# against W5's hand-written walker: natural only, recorded and not gated (§9.2's
# boxed-recursion row).
#
# Tables: instructions per item and gen ÷ hand (natural) or gen − hand (out of line);
# allocations per item (valgrind memcheck on a `--allocator system` build, N =
# ALLOC_COUNT against the same N unconsumed); `size_of` each iterator; the out-of-line
# `next` steps (`nm --size-sort`, named by the C struct's comment); then the gated cells
# of §9.2's M1 table with PASS or MISS. Every run checks that both arms print the same
# sum.
#
# A compiler without `gen` (or HAND_ONLY=1) builds the file with its `gen` arms replaced
# by stubs: only the hand-written columns are filled and no gate is judged.
#
# Usage: YO=<yo-binary> [YO_STD=<std-dir>] [COUNT=1000000] [ALLOC_COUNT=100000]
#          [CCS="gcc clang"] [WORKLOADS="1 2 3 4 5 6 7 8"] [RESULTS=<dir>] [HAND_ONLY=1]
#          [YO_COMMIT=<the compiler's commit, recorded on the first line>] [BUILD_ONLY=1 | REUSE=1]
#          scripts/bench-generators.sh
# RESULTS keeps the binaries, the emitted C and raw.tsv (one line per measurement).
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
YO="${YO:-yo}"
COUNT="${COUNT:-1000000}"
ALLOC_COUNT="${ALLOC_COUNT:-100000}"
CCS="${CCS:-gcc clang}"
WORKLOADS="${WORKLOADS:-1 2 3 4 5 6 7 8}"
if [ -n "${RESULTS:-}" ]; then
  OUT="${RESULTS}"
  mkdir -p "${OUT}"
else
  OUT="$(mktemp -d)"
  trap 'rm -rf "${OUT}"' EXIT
fi
std_args=()
[ -n "${YO_STD:-}" ] && std_args=(--std-path "${YO_STD}")

# ---- the source: with the gen arms, or with stubs in their place ----
src="${OUT}/generators.yo"
if [ -z "${HAND_ONLY:-}" ]; then
  cat > "${OUT}/probe.yo" <<'EOF'
g :: (fn(n : i64) -> Impl(Iterator(Item := i64)))(
  gen({ n }() => {
    yield(n);
  })
);
main :: (fn() -> unit)({
  for(g(i64(1)), v => ());
});
export(main);
EOF
  if ! "${YO}" check "${OUT}/probe.yo" "${std_args[@]}" >"${OUT}/probe.log" 2>&1; then
    echo "this compiler does not build a gen block (${OUT}/probe.log): hand-written arms only"
    HAND_ONLY=1
  fi
fi
if [ -n "${HAND_ONLY:-}" ]; then
  cat > "${OUT}/stubs.yo" <<'EOF'
{ panic } :: import("std/assert");
_gen_natural :: (fn(w : i64, count : i64, data : &ArrayList(i64), words : &ArrayList(u8), tree : &ArrayList(TNode), root : i64) -> i64)(
  panic("this build has no gen arms")
);
_gen_box :: (fn(w : i64, count : i64, data : ArrayList(i64), words : ArrayList(u8), tree : ArrayList(TNode), root : i64) -> Box(Dyn(Iterator(Item := i64))))(
  panic("this build has no gen arms")
);
_gen_sizes :: (fn() -> unit)(println(`size gen none`));
_gen_rec :: (fn(t : Rc(ArrayList(TNode)), root : i64) -> i64)(panic("this build has no gen arms"));
EOF
  sed -e '/^\/\/ gen-arm:begin/,/^\/\/ gen-arm:end/{/^\/\/ gen-arm:end/r '"${OUT}/stubs.yo"'
d}' "${HERE}/bench/generators.yo" > "${src}"
  ARMS="0"
else
  cp "${HERE}/bench/generators.yo" "${src}"
  ARMS="0 1"
fi

# ---- the counter ----
PERF="${PERF:-$(command -v perf 2>/dev/null || ls /nix/store/*-perf-linux-*/bin/perf 2>/dev/null | head -1 || true)}"
if [ -n "${PERF}" ] && "${PERF}" stat -x, -e instructions:u -o "${OUT}/perf-probe" true 2>/dev/null &&
  grep -qE '^[0-9]+,,instructions' "${OUT}/perf-probe"; then
  counter=perf
elif command -v valgrind >/dev/null 2>&1; then
  counter=callgrind
else
  echo "neither a working perf nor valgrind is available" >&2
  exit 2
fi
echo "compiler: $("${YO}" --version 2>&1 | head -1) at ${YO}${YO_COMMIT:+, commit ${YO_COMMIT}}; std: ${YO_STD:-bundled}; counter: ${counter} (user-space instructions); items: ${COUNT}"

# ---- the builds: one per C compiler, plus a system-allocator build for the allocation count ----
# BUILD_ONLY=1 stops after them; REUSE=1 (same RESULTS) skips them, so the counting can run
# under its own (exclusive) heavy-lock ticket.
[ -n "${REUSE:-}" ] || for cc in ${CCS}; do
  command -v "${cc}" >/dev/null 2>&1 || { echo "skipping ${cc}: not found"; continue; }
  "${YO}" compile "${src}" "${std_args[@]}" --optimize 2 --cc "${cc}" --emit-c -o "${OUT}/bench-${cc}" > "${OUT}/build-${cc}.log" 2>&1 ||
    { echo "build with ${cc} failed: ${OUT}/build-${cc}.log" >&2; tail -30 "${OUT}/build-${cc}.log" >&2; exit 1; }
done
first_cc=""
for cc in ${CCS}; do [ -x "${OUT}/bench-${cc}" ] && { first_cc=${cc}; break; }; done
[ -n "${first_cc}" ] || { echo "no C compiler of CCS built the benchmark" >&2; exit 1; }
[ -n "${REUSE:-}" ] || "${YO}" compile "${src}" "${std_args[@]}" --optimize 2 --cc "${first_cc}" --allocator system -o "${OUT}/bench-alloc" > "${OUT}/build-alloc.log" 2>&1 ||
  { echo "the system-allocator build failed: ${OUT}/build-alloc.log" >&2; exit 1; }
[ -z "${BUILD_ONLY:-}" ] || { echo "built in ${OUT}"; exit 0; }

raw="${OUT}/raw.tsv"
rm -f "${OUT}/wrong.txt"
printf 'what\tcc\tw\tgen\tout\tvalue\n' > "${raw}"

instructions() { # <binary> <env...>: user-space instructions of one run
  local bin=$1
  shift
  if [ "${counter}" = perf ]; then
    env "$@" "${PERF}" stat -x, -e instructions:u -o "${OUT}/stat" "${bin}" > "${OUT}/run.out" 2> "${OUT}/run.err" || true
    n=$(sed -n 's/^\([0-9]*\),,instructions.*/\1/p' "${OUT}/stat")
  else
    n=$(env "$@" valgrind --tool=callgrind --callgrind-out-file=/dev/null "${bin}" 2>&1 > "${OUT}/run.out" |
      sed -n 's/^==[0-9]*== Collected : \([0-9]*\).*/\1/p')
  fi
  # A run that does not print its sum line crashed: its cell reads CRASH (a MISS when gated).
  if grep -q ' sum ' "${OUT}/run.out"; then echo "${n}"; else echo CRASH; fi
}

sum_of() { sed -n 's/.* sum \(-\{0,1\}[0-9]*\)$/\1/p' "${OUT}/run.out"; }

per_item() { # <binary> <w> <gen> <out>: instructions per item (the consumed run's output stays in run.out)
  local bin=$1 w=$2 g=$3 o=$4 full base
  base=$(instructions "${bin}" BENCH_W="${w}" BENCH_GEN="${g}" BENCH_OUT="${o}" BENCH_COUNT="${COUNT}" BENCH_CONSUME=0)
  full=$(instructions "${bin}" BENCH_W="${w}" BENCH_GEN="${g}" BENCH_OUT="${o}" BENCH_COUNT="${COUNT}")
  if [ "${base}" = CRASH ] || [ "${full}" = CRASH ]; then
    echo CRASH
    return
  fi
  awk "BEGIN { printf \"%.2f\", (${full} - ${base}) / ${COUNT} }"
}
num() { case "$1" in '' | CRASH | WRONG | -) return 1 ;; esac; }

heap_allocs() { # <env...>: allocations of one run of the system-allocator build
  env "$@" valgrind --tool=memcheck --leak-check=no "${OUT}/bench-alloc" 2>&1 >/dev/null |
    sed -n 's/^==[0-9]*== *total heap usage: \([0-9,]*\) allocs.*/\1/p' | tr -d , || true
}

label() {
  case "$1" in
    1) echo "W1 count 0..n" ;;
    2) echo "W2 filter then map" ;;
    3) echo "W3 flatten rows x cols" ;;
    4) echo "W4 words of a buffer" ;;
    5) echo "W5 tree, stack as a local" ;;
    6) echo "W6 owned buffer, drop glue" ;;
    7) echo "W7 create, take 3, drop" ;;
    8) echo "W8 tree, boxed recursion" ;;
  esac
}
outs() { # <w>: the consumption modes measured (W8 has no out-of-line arm)
  if [ "$1" = 8 ]; then echo 0; else echo 0 1; fi
}

declare -A IPI
sum_fault=0
echo
echo "== instructions per item: hand / gen, then gen ÷ hand (natural) or gen − hand (out of line)"
printf '%-28s' workload
for cc in ${CCS}; do [ -x "${OUT}/bench-${cc}" ] && printf ' %26s %26s' "${cc}" "${cc} out of line"; done
printf '\n'
for w in ${WORKLOADS}; do
  printf '%-28s' "$(label "${w}")"
  for cc in ${CCS}; do
    bin="${OUT}/bench-${cc}"
    [ -x "${bin}" ] || continue
    for o in 0 1; do
      if [ "$(outs "${w}")" = 0 ] && [ "${o}" = 1 ]; then
        printf ' %26s' "-"
        continue
      fi
      hand_sum=""
      for g in ${ARMS}; do
        v=$(per_item "${bin}" "${w}" "${g}" "${o}")
        LAST_SUM=$(sum_of)
        IPI["${cc},${w},${g},${o}"]=${v}
        printf 'ipi\t%s\t%s\t%s\t%s\t%s\n' "${cc}" "${w}" "${g}" "${o}" "${v}" >> "${raw}"
        if [ "${g}" = 0 ]; then
          hand_sum=${LAST_SUM}
        elif [ "${v}" != CRASH ] && [ "${LAST_SUM}" != "${hand_sum}" ]; then
          # A wrong answer is a failed cell (WRONG, a MISS when gated), not a number.
          echo "W${w} ${cc} out=${o}: gen sum ${LAST_SUM}, hand ${hand_sum}" >> "${OUT}/wrong.txt"
          IPI["${cc},${w},${g},${o}"]=WRONG
          sum_fault=1
        fi
      done
      h=${IPI["${cc},${w},0,${o}"]}
      if [ "${ARMS}" = 0 ]; then
        cell="${h}/-"
      elif ! num "${h}" || ! num "${IPI["${cc},${w},1,${o}"]}"; then
        cell="${h}/${IPI["${cc},${w},1,${o}"]}"
      elif [ "${o}" = 0 ]; then
        cell="${h}/${IPI["${cc},${w},1,${o}"]} = $(awk "BEGIN { printf \"%.2f\", ${IPI["${cc},${w},1,${o}"]} / ${h} }")"
      else
        cell="${h}/${IPI["${cc},${w},1,${o}"]} = $(awk "BEGIN { printf \"%+.1f\", ${IPI["${cc},${w},1,${o}"]} - ${h} }")"
      fi
      printf ' %26s' "${cell}"
    done
  done
  printf '\n'
done

declare -A ALLOC
echo
if command -v valgrind >/dev/null 2>&1; then
  echo "== allocations per item while consuming ${ALLOC_COUNT} (${first_cc}, --allocator system, valgrind): hand / gen"
  printf '%-28s %18s %18s\n' workload natural "out of line"
  for w in ${WORKLOADS}; do
    printf '%-28s' "$(label "${w}")"
    for o in $(outs "${w}"); do
      cell=""
      for g in ${ARMS}; do
        base=$(heap_allocs BENCH_W="${w}" BENCH_GEN="${g}" BENCH_OUT="${o}" BENCH_COUNT="${ALLOC_COUNT}" BENCH_CONSUME=0)
        full=$(heap_allocs BENCH_W="${w}" BENCH_GEN="${g}" BENCH_OUT="${o}" BENCH_COUNT="${ALLOC_COUNT}")
        v=CRASH
        [ -n "${base}" ] && [ -n "${full}" ] && v=$(awk "BEGIN { printf \"%.4f\", (${full} - ${base}) / ${ALLOC_COUNT} }")
        ALLOC["${w},${g},${o}"]=${v}
        printf 'alloc\t%s\t%s\t%s\t%s\t%s\n' "${first_cc}" "${w}" "${g}" "${o}" "${v}" >> "${raw}"
        cell="${cell:+${cell}/}${v}"
      done
      printf ' %18s' "${cell}"
    done
    printf '\n'
  done
else
  echo "== allocations: skipped (no valgrind)"
fi

declare -A SIZE
echo
echo "== size_of each iterator (bytes): hand / gen"
BENCH_SIZES=1 "${OUT}/bench-${first_cc}" > "${OUT}/sizes.txt"
while read -r _ arm wl n; do
  [ "${arm}" = gen ] && [ "${wl}" = none ] && continue
  SIZE["${arm},${wl}"]=${n}
  printf 'size\t-\t%s\t%s\t-\t%s\n' "${wl#W}" "$([ "${arm}" = gen ] && echo 1 || echo 0)" "${n}" >> "${raw}"
done < "${OUT}/sizes.txt"
for w in 1 2 3 4 5 6; do
  printf '%-28s %6s / %s\n' "$(label "${w}")" "${SIZE["hand,W${w}"]:--}" "${SIZE["gen,W${w}"]:--}"
done

echo
echo "== the out-of-line next steps (nm --size-sort, bytes; a thunk under 16 bytes is followed to its jump target)"
for cc in ${CCS}; do
  bin="${OUT}/bench-${cc}"
  [ -x "${bin}" ] || continue
  csrc="${OUT}/bench-${cc}.c"
  echo "${cc}:"
  nm --size-sort -S "${bin}" | awk '$4 ~ /_(next|step)$/ { print strtonum("0x" $2), $4, $1 }' | while read -r size sym addr; do
    hash=$(printf '%s' "${sym}" | sed -n 's/^__yo_wrap___yo_t_\([0-9]*\)___.*/\1/p')
    name="${sym}"
    if [ -n "${hash}" ] && [ -f "${csrc}" ]; then
      name=$(sed -n "s|^struct __yo_t_${hash}_struct { // \(.*\)$|\1|p" "${csrc}" | head -1)
      [ -n "${name}" ] || name="__yo_t_${hash}"
    fi
    extra=""
    if [ "${size}" -lt 16 ]; then
      target=$(objdump -d --start-address="0x${addr}" --stop-address="$(printf '0x%x' $((0x${addr} + size)))" "${bin}" |
        sed -n 's/.*jmp *[0-9a-f]* <\([^>+]*\)>.*/\1/p' | head -1)
      if [ -n "${target}" ]; then
        tsize=$(nm -S "${bin}" | awk -v t="${target}" '$4 == t { print strtonum("0x" $2) }' | head -1)
        extra=" -> ${tsize:-?}"
      fi
    fi
    printf '  %6s%s  %s\n' "${size}" "${extra}" "${name}"
    printf 'nm\t%s\t-\t-\t-\t%s%s %s\n' "${cc}" "${size}" "${extra}" "${name}" >> "${raw}"
  done
done

[ "${sum_fault}" = 0 ] || { echo; echo "WRONG cells (a gen arm's sum differs from the hand-written arm's):"; cat "${OUT}/wrong.txt"; }
if [ "${ARMS}" = 0 ]; then
  echo
  echo "no gen arms built: no gate judged"
  exit 0
fi

# ---- the gated cells of §9.2 (M1) ----
echo
echo "== §9.2 (M1) gated cells"
misses=0
verdict() { # <ok 0|1> <text>
  if [ "$1" = 1 ]; then echo "PASS  $2"; else echo "MISS  $2"; misses=$((misses + 1)); fi
}
le() { num "$1" && awk "BEGIN { exit !($1 <= $2) }" && echo 1 || echo 0; }
for cc in ${CCS}; do
  [ -x "${OUT}/bench-${cc}" ] || continue
  for w in ${WORKLOADS}; do
    h=${IPI["${cc},${w},0,0"]}
    g=${IPI["${cc},${w},1,0"]}
    r=${g}
    num "${h}" && num "${g}" && r=$(awk "BEGIN { printf \"%.2f\", ${g} / ${h} }")
    ho=${IPI["${cc},${w},0,1"]:--}
    go=${IPI["${cc},${w},1,1"]:--}
    d=${go}
    num "${ho}" && num "${go}" && d=$(awk "BEGIN { printf \"%.1f\", ${go} - ${ho} }")
    case "${w}" in
      1 | 3 | 4 | 5 | 6)
        verdict "$(le "${r}" 1.25)" "W${w} ${cc} natural gen÷hand ${r} <= 1.25"
        verdict "$(le "${d}" 24)" "W${w} ${cc} out of line gen−hand ${d} <= 24 instructions"
        ;;
      2 | 7)
        if [ "${cc}" = clang ]; then
          verdict "$(le "${r}" 1.5)" "W${w} clang natural gen÷hand ${r} <= 1.5"
        else
          echo "rec.  W${w} ${cc} natural gen÷hand ${r} (recorded)"
        fi
        echo "rec.  W${w} ${cc} out of line gen−hand ${d} (recorded)"
        [ "${w}" = 2 ] && [ "$(le "${r}" 2.0)" = 0 ] && echo "NOTE  W2 ${cc} natural ${r} > 2.0: investigate (§9.2)"
        ;;
      8)
        echo "rec.  W8 ${cc} natural gen÷hand ${r} (boxed recursion, recorded)"
        ;;
    esac
  done
done
if command -v valgrind >/dev/null 2>&1; then
  for w in ${WORKLOADS}; do
    if [ "${w}" = 8 ]; then
      echo "rec.  W8 allocations per item, hand / gen ${ALLOC["8,0,0"]:-} / ${ALLOC["8,1,0"]:-} (boxed recursion allocates, recorded)"
      continue
    fi
    d=CRASH
    num "${ALLOC["${w},1,0"]}" && num "${ALLOC["${w},0,0"]}" && d=$(awk "BEGIN { printf \"%.4f\", ${ALLOC["${w},1,0"]} - ${ALLOC["${w},0,0"]} }")
    verdict "$(le "${d}" 0)" "W${w} allocations per item, gen beyond hand ${d} <= 0 (natural)"
  done
fi
for w in 1 3 4 6; do
  bound=8
  [ "${w}" = 6 ] && bound=16
  hs=${SIZE["hand,W${w}"]:-0}
  gs=${SIZE["gen,W${w}"]:-0}
  verdict "$(le "${gs}" $((hs + bound)))" "W${w} size_of gen ${gs} <= hand ${hs} + ${bound}"
done
echo
if [ "${misses}" = 0 ]; then echo "M1: every gated cell passes"; else echo "M1: ${misses} gated cell(s) miss"; fi
