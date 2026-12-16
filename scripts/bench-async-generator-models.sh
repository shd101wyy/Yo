#!/usr/bin/env bash
# The C model of the async generator lowering as a benchmark (plans/backlog/ASYNC_GENERATORS.md
# §4 and §8's gate A; AG-0b). scripts/bench/models/async-generators.c is written by hand, not
# compiler output: each workload as the hand-written `Stream` and as the proposed lowering (one
# struct, one step function, a 24-byte `next` future). It is built with gcc and clang at -O2,
# with every `next` future's resume free to inline and forced out of line (-DNOINL).
#
# The figure is user-space instructions per item, measured as scripts/bench-generator-models.sh
# measures: each mode runs twice at the same size, with and without its consumption
# (BENCH_CONSUME=0 keeps the setup), and the difference is divided by the items. A count, not a
# clock, so it is deterministic on a shared machine. Uses `perf stat -e instructions:u` when perf
# can count, else `valgrind --tool=callgrind`; the first line says which.
#
# Tables: instructions per item, hand / gen and gen ÷ hand, compared with §8's 1.25 (the inline
# columns are AG-1's gate, which is judged on the compiler's own output; a model cell over it is
# recorded as "over", it is where AG-1's one repair round will look; out of line is recorded); suspensions and allocations per run (§8: 0 cells
# per item and per generator beyond the hand-written arm; the one buffer of A5 is in both arms);
# sizeof against §8's bound (the hand-written struct plus its `next` frame plus 32 bytes); the AG16
# abort checks (under -fsanitize=address,undefined when the compiler has it).
#
# Usage: [COUNT=1000000] [CCS="gcc clang"] scripts/bench-async-generator-models.sh
# Exit status: 0 when every check holds (the same sums, suspensions and allocations in both arms,
# sizeof within the bound, the AG16 abort), 1 otherwise. A ratio over 1.25 is a finding, not a failure.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
COUNT="${COUNT:-1000000}"
CCS="${CCS:-gcc clang}"
GATE="1.25"
OUT="$(mktemp -d)"
trap 'rm -rf "${OUT}"' EXIT
fail=0

if perf stat -x, -e instructions:u -o "${OUT}/probe" true 2>/dev/null &&
  grep -qE '^[0-9]+,,instructions' "${OUT}/probe"; then
  counter=perf
elif command -v valgrind >/dev/null 2>&1; then
  counter=callgrind
else
  echo "neither a working perf nor valgrind is available" >&2
  exit 2
fi
echo "counter: ${counter} (user-space instructions); items: ${COUNT}; cc: ${CCS}"

instructions() { # <binary> <env...>: instructions of one run
  local bin=$1
  shift
  if [ "${counter}" = perf ]; then
    env "$@" perf stat -x, -e instructions:u -o "${OUT}/stat" "${bin}" >/dev/null
    sed -n 's/^\([0-9]*\),,instructions.*/\1/p' "${OUT}/stat"
  else
    env "$@" valgrind --tool=callgrind --callgrind-out-file=/dev/null "${bin}" 2>&1 >/dev/null |
      sed -n 's/^==[0-9]*== Collected : \([0-9]*\).*/\1/p'
  fi
}

field() { # <binary> <mode> <count> <key>: the number after <key> in the run's output line
  BENCH_MODE="$2" BENCH_COUNT="$3" "$1" | awk -v k="$4" '{ for (i = 1; i < NF; i++) if ($i == k) { print $(i + 1); exit } }'
}

per_unit() { # <binary> <mode> <count>: instructions per unit (item yielded)
  local bin=$1 mode=$2 count=$3 full base units
  full=$(instructions "${bin}" BENCH_MODE="${mode}" BENCH_COUNT="${count}")
  base=$(instructions "${bin}" BENCH_MODE="${mode}" BENCH_COUNT="${count}" BENCH_CONSUME=0)
  units=$(field "${bin}" "${mode}" "${count}" units)
  awk "BEGIN { printf \"%.2f\", (${full} - ${base}) / ${units} }"
}

for cc in ${CCS}; do
  command -v "${cc}" >/dev/null 2>&1 || { echo "skipping ${cc}: not found"; continue; }
  "${cc}" -O2 -o "${OUT}/m-${cc}-inline" "${HERE}/bench/models/async-generators.c"
  "${cc}" -O2 -DNOINL -o "${OUT}/m-${cc}-noinline" "${HERE}/bench/models/async-generators.c"
done

echo
echo "== async generators (ASYNC_GENERATORS.md §8, gate A): instructions per item, hand/gen = gen÷hand"
printf '%-36s' "workload"
for cc in ${CCS}; do printf ' %24s %24s' "${cc}" "${cc} out of line"; done
printf '\n'
rows="A1:countdown,_no_await A2:map_over_a_channel A3:a_filter_loop A4:one_await_per_64_items A5:owned_buffer,_await_and_yield"
for row in ${rows}; do
  IFS=: read -r tag label <<<"${row}"
  printf '%-36s' "${tag} ${label//_/ }"
  for cc in ${CCS}; do
    for variant in inline noinline; do
      bin="${OUT}/m-${cc}-${variant}"
      [ -x "${bin}" ] || { printf ' %24s' -; continue; }
      h=$(per_unit "${bin}" "${tag}-hand" "${COUNT}")
      g=$(per_unit "${bin}" "${tag}-gen" "${COUNT}")
      r=$(awk "BEGIN { printf \"%.2f\", ${g} / ${h} }")
      mark=""
      if [ "${variant}" = inline ]; then
        if awk "BEGIN { exit !(${r} <= ${GATE}) }"; then mark=" ok"; else mark=" over"; fi
      fi
      printf ' %24s' "${h}/${g} = ${r}${mark}"
    done
  done
  printf '\n'
done
echo "(inline columns are compared with ${GATE}, §8's bound for AG-1's build; out of line is recorded)"

first="$(set -- ${CCS}; echo "$1")"
bin="${OUT}/m-${first}-inline"
echo
echo "== suspensions and allocations over ${COUNT} items (${first}, inline); gen must equal hand"
for tag in A1 A2 A3 A4 A5; do
  ha=$(field "${bin}" "${tag}-hand" "${COUNT}" allocations)
  ga=$(field "${bin}" "${tag}-gen" "${COUNT}" allocations)
  hw=$(field "${bin}" "${tag}-hand" "${COUNT}" awaits)
  gw=$(field "${bin}" "${tag}-gen" "${COUNT}" awaits)
  hs=$(field "${bin}" "${tag}-hand" "${COUNT}" sum)
  gs=$(field "${bin}" "${tag}-gen" "${COUNT}" sum)
  verdict=ok
  if [ "${ha}" != "${ga}" ] || [ "${hw}" != "${gw}" ] || [ "${hs}" != "${gs}" ]; then verdict=MISMATCH; fail=1; fi
  printf '%-4s allocations %s/%s  suspensions %s/%s  sums equal %s  %s\n' "${tag}" "${ha}" "${ga}" "${hw}" "${gw}" \
    "$([ "${hs}" = "${gs}" ] && echo yes || echo no)" "${verdict}"
done

echo
echo "== sizeof (bytes): the bound is hand + frame + 32"
BENCH_MODE=sizes "${bin}" | while read -r tag name _ h _ f _ g _ n _ b; do
  verdict=ok
  [ "${g}" -le "${b}" ] || verdict=MISS
  printf '%-3s %-14s hand %3s  hand next frame %3s  gen S %3s  gen next future %3s  bound %3s  %s\n' "${tag}" "${name}" "${h}" "${f}" "${g}" "${n}" "${b}" "${verdict}"
done | tee "${OUT}/sizes"
grep -q MISS "${OUT}/sizes" && fail=1

echo
echo "== AG16: the next is aborted at the third await (count 1000)"
san=""
for cc in ${CCS}; do
  if "${cc}" -fsanitize=address,undefined -o "${OUT}/san" "${HERE}/bench/models/async-generators.c" 2>/dev/null; then san="${OUT}/san"; break; fi
done
chk="${san:-${bin}}"
echo "built with: $([ -n "${san}" ] && echo 'address,undefined sanitizers' || echo 'no sanitizers (the compiler has none)')"
set +e
BENCH_MODE=A5-abort BENCH_COUNT=1000 "${chk}"
rc=$?
[ "${rc}" = 0 ] || { echo "A5-abort: rc ${rc}, expected 0"; fail=1; }
{ BENCH_MODE=A5-abort-trap BENCH_COUNT=1000 "${bin}" >/dev/null 2>&1; } 2>/dev/null
rc=$?
if [ "${rc}" = 134 ]; then echo "next after the abort traps: rc 134 (a panic)"; else echo "next after the abort: rc ${rc}, expected 134"; fail=1; fi
hand=$(BENCH_MODE=A5-hand BENCH_COUNT=1000 "${chk}" | awk '{ for (i = 1; i < NF; i++) if ($i == "sum") print $(i + 1) }')
BENCH_MODE=A5-abort-hand BENCH_COUNT=1000 "${chk}" | tee "${OUT}/hand"
rc=${PIPESTATUS[0]}
[ "${rc}" = 0 ] || { echo "A5-abort-hand: rc ${rc}"; fail=1; }
if grep -q "sum ${hand}," "${OUT}/hand"; then echo "the hand-written stream survives its aborted next: same sum as an uninterrupted run (${hand})"; else echo "the hand-written stream's sum differs from an uninterrupted run (${hand})"; fail=1; fi
set -e
echo
if [ "${fail}" = 0 ]; then echo "the model: every check holds"; else echo "the model: a MISS or MISMATCH above"; fi
exit "${fail}"
