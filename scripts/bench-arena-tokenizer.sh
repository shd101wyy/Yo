#!/usr/bin/env bash
# ZIG_STYLE_ALLOCATORS A4's benchmark (plans/backlog/ZIG_STYLE_ALLOCATORS.md §5):
# a tokenizer that allocates one record per token over the global heap, A3's
# `ArenaAllocator` and A4's origin `Arena` (scripts/bench/arena-tokenizer.yo).
# Runs REPS interleaved rounds of each mode and prints the median ns per token
# and each mode's ratio to the heap's. Wall clock: informational on a shared
# machine, not a CI gate.
#
# Usage: YO=<yo-binary> YO_STD=<std-dir> [REPS=7] [BENCH_KB=1024] [BENCH_ROUNDS=20] scripts/bench-arena-tokenizer.sh
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
YO="${YO:?set YO to the yo binary}"
: "${YO_STD:?set YO_STD to the std directory}"
REPS="${REPS:-7}"
OUT="$(mktemp -d)"
trap 'rm -rf "${OUT}"' EXIT
"${YO}" compile "${HERE}/bench/arena-tokenizer.yo" --std-path "${YO_STD}" --optimize 2 -o "${OUT}/bench" > /dev/null
MODES="heap arena bump"
for r in $(seq "${REPS}"); do
  for m in ${MODES}; do
    BENCH_MODE="${m}" "${OUT}/bench" >> "${OUT}/${m}"
  done
done
median() { # <mode>: the median ns per token of its `<mode> ns N items M` lines
  awk '{ printf "%.3f\n", $3 / $5 }' "${OUT}/${1}" | sort -n |
    awk '{ a[NR] = $1 } END { print a[int((NR + 1) / 2)] }'
}
heap=$(median heap)
printf '%-8s %12s %10s\n' mode ns/token vs-heap
for m in ${MODES}; do
  v=$(median "${m}")
  printf '%-8s %12s %10.2f\n' "${m}" "${v}" "$(awk "BEGIN{print ${v}/${heap}}")"
done
sed -n 's/.* tokens \([0-9]*\) checksum.*/tokens per round: \1/p' "${OUT}/heap" | head -1
