#!/usr/bin/env bash
# The C models of the generator and coroutine lowerings as a benchmark
# (plans/reference/GENERATORS.md §9.2's model column, G-0c; COROUTINES.md §5's table,
# C-0b). scripts/bench/models/generators.c and coroutines.c are written by hand, not
# compiler output: each workload as the hand-written iterator or state machine and as
# the proposed lowering. They are built with gcc and clang at -O2, with every step free
# to inline and forced out of line (-DNOINL).
#
# The figure is user-space instructions per item, measured as AFA-0 measures
# (scripts/bench-async-chain.sh): each mode runs twice at the same size, with and
# without its consumption (BENCH_CONSUME=0 keeps the setup), and the difference is
# divided by the items. A count, not a clock, so it is deterministic on a shared
# machine. Uses `perf stat -e instructions:u` when perf can count, else
# `valgrind --tool=callgrind`.
#
# Tables: instructions per item for each form and the ratio of the lowering to the
# hand-written form; allocations made while consuming; sizeof each frame; the size of
# each out-of-line step (`nm --size-sort`).
#
# Usage: [COUNT=1000000] [CCS="gcc clang"] scripts/bench-generator-models.sh
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
COUNT="${COUNT:-1000000}"
CCS="${CCS:-gcc clang}"
OUT="$(mktemp -d)"
trap 'rm -rf "${OUT}"' EXIT

if perf stat -x, -e instructions:u -o "${OUT}/probe" true 2>/dev/null &&
  grep -qE '^[0-9]+,,instructions' "${OUT}/probe"; then
  counter=perf
elif command -v valgrind >/dev/null 2>&1; then
  counter=callgrind
else
  echo "neither a working perf nor valgrind is available" >&2
  exit 2
fi
echo "counter: ${counter} (user-space instructions); items: ${COUNT}"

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

per_unit() { # <binary> <mode> <count> [chunk]: instructions per unit, and the units
  local bin=$1 mode=$2 count=$3 chunk=${4:-0}
  local full base units
  full=$(instructions "${bin}" BENCH_MODE="${mode}" BENCH_COUNT="${count}" BENCH_CHUNK="${chunk}")
  base=$(instructions "${bin}" BENCH_MODE="${mode}" BENCH_COUNT="${count}" BENCH_CHUNK="${chunk}" BENCH_CONSUME=0)
  units=$(BENCH_MODE="${mode}" BENCH_COUNT="${count}" BENCH_CHUNK="${chunk}" "${bin}" | awk '{ for (i = 1; i < NF; i++) if ($i == "units") { print $(i + 1); exit } } END { }')
  [ -n "${units}" ] || units=${count}
  awk "BEGIN { printf \"%.2f\", (${full} - ${base}) / ${units} }"
}

allocs() { # <binary> <mode> <count> [chunk]: allocations made while consuming
  BENCH_MODE="$2" BENCH_COUNT="$3" BENCH_CHUNK="${4:-0}" "$1" | sed -n 's/.*allocations \([0-9]*\).*/\1/p'
}

for cc in ${CCS}; do
  command -v "${cc}" >/dev/null 2>&1 || { echo "skipping ${cc}: not found"; continue; }
  for variant in inline noinline; do
    flags="-O2"
    [ "${variant}" = noinline ] && flags="-O2 -DNOINL"
    # shellcheck disable=SC2086
    "${cc}" ${flags} -o "${OUT}/gen-${cc}-${variant}" "${HERE}/bench/models/generators.c"
    # shellcheck disable=SC2086
    "${cc}" ${flags} -o "${OUT}/coro-${cc}-${variant}" "${HERE}/bench/models/coroutines.c"
  done
done

echo
echo "== generators (GENERATORS.md §9.2): instructions per item, gen / hand"
printf '%-34s' "workload (hand/gen = gen÷hand)"
for cc in ${CCS}; do printf ' %22s %22s' "${cc}" "${cc} out of line"; done
printf '\n'
rows="W1:W1-hand:W1-gen:count_0..n W2:W2-hand:W2-gen:filter_then_map W3:W3-hand:W3-gen:flatten_rows_x_cols W4:W4-hand:W4-gen:words_of_a_buffer W5:W5-hand:W5-gen:tree,_stack_as_a_local W6:W6-hand:W6-gen:owned_buffer,_drop_glue W7:W7-hand:W7-gen:create,_take_3,_drop W1s:W1-hand:W1-spill:count,_spilled_at_the_yield W6s:W6-hand:W6-spill:owned_buffer,_spilled W7s:W7-hand:W7-spill:take_3,_spilled W5b:W5-hand:W5-boxed:tree,_boxed_recursion W5d:W5-hand:W5-leaf:tree,_leaf-direct_(G-6)"
for row in ${rows}; do
  IFS=: read -r tag hand gen label <<<"${row}"
  n=${COUNT}
  case "${tag}" in W7*) n=$((COUNT / 10)) ;; esac
  printf '%-34s' "${tag} ${label//_/ }"
  for cc in ${CCS}; do
    for variant in inline noinline; do
      bin="${OUT}/gen-${cc}-${variant}"
      [ -x "${bin}" ] || { printf ' %22s' -; continue; }
      h=$(per_unit "${bin}" "${hand}" "${n}")
      g=$(per_unit "${bin}" "${gen}" "${n}")
      printf ' %22s' "${h}/${g} = $(awk "BEGIN { printf \"%.2f\", ${g} / ${h} }")"
    done
  done
  printf '\n'
done

echo
echo "== generators: allocations while consuming ${COUNT} items (gcc, inline)"
bin="${OUT}/gen-$(set -- ${CCS}; echo "$1")-inline"
for mode in W1-hand W1-gen W2-gen W3-gen W4-gen W5-gen W6-hand W6-gen W7-gen W5-boxed W5-leaf; do
  n=${COUNT}
  case "${mode}" in W7-*) n=$((COUNT / 10)) ;; esac
  printf '%-10s %s\n' "${mode}" "$(allocs "${bin}" "${mode}" "${n}")"
done
echo
echo "== generators: sizeof (bytes)"
BENCH_MODE=sizes "${bin}"

echo
echo "== coroutines (COROUTINES.md §5), workload P: instructions per byte"
printf '%-8s' chunk
for cc in ${CCS}; do printf ' %30s %30s' "${cc} co/hw gq/hw" "${cc} out of line"; done
printf '\n'
bytes=$((COUNT * 4))
for k in 1 16 256 4096 65536; do
  printf '%-8s' "${k}"
  for cc in ${CCS}; do
    for variant in inline noinline; do
      bin="${OUT}/coro-${cc}-${variant}"
      [ -x "${bin}" ] || { printf ' %30s' -; continue; }
      hw=$(per_unit "${bin}" P-hw "${bytes}" "${k}")
      co=$(per_unit "${bin}" P-co "${bytes}" "${k}")
      gq=$(per_unit "${bin}" P-gq "${bytes}" "${k}")
      printf ' %30s' "$(awk "BEGIN { printf \"%.2f %.2f (hw %.2f)\", ${co} / ${hw}, ${gq} / ${hw}, ${hw} }")"
    done
  done
  printf '\n'
done
printf '%-8s' mean
for cc in ${CCS}; do
  for variant in inline noinline; do
    bin="${OUT}/coro-${cc}-${variant}"
    [ -x "${bin}" ] || { printf ' %30s' -; continue; }
    hw=$(per_unit "${bin}" M-hw "${COUNT}")
    co=$(per_unit "${bin}" M-co "${COUNT}")
    printf ' %30s' "$(awk "BEGIN { printf \"co/hw %.2f (hw %.2f)\", ${co} / ${hw}, ${hw} }")"
  done
done
printf '\n'
echo
echo "== coroutines: allocations (chunk 16), sizeof"
bin="${OUT}/coro-$(set -- ${CCS}; echo "$1")-inline"
for mode in P-hw P-co P-gq; do printf '%-6s %s\n' "${mode}" "$(allocs "${bin}" "${mode}" "${bytes}" 16)"; done
BENCH_MODE=sizes "${bin}"

echo
echo "== the out-of-line steps (nm --size-sort, bytes)"
for cc in ${CCS}; do
  [ -x "${OUT}/gen-${cc}-noinline" ] || continue
  printf '%s:' "${cc}"
  nm --size-sort -S "${OUT}/gen-${cc}-noinline" "${OUT}/coro-${cc}-noinline" 2>/dev/null |
    awk '$4 ~ /_(next|resume|feed|step)$/ { printf " %s=%d", $4, strtonum("0x" $2) }'
  printf '\n'
done
