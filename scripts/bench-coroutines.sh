#!/usr/bin/env bash
# The coroutine benchmarks of plans/backlog/COROUTINES.md §5 on a compiler with `coro`
# (C-1): scripts/bench/coroutines.yo holds workload P (a frame decoder fed in chunks)
# and workload M (a running mean), each as a hand-written type implementing
# `Coroutine(R)` and as a `coro` block, both built by YO at `--optimize 2` with each C
# compiler of CCS and resumed through the same generic consumer.
#
# The figure is user-space instructions per unit (a stream byte for P, a resume for M),
# measured as scripts/bench-generators.sh measures: each mode runs at N units and again
# with its consumption switched off (BENCH_CONSUME=0, the same setup), and the difference
# is divided by the units. `perf stat -e instructions:u` (PERF, else `perf` on PATH, else
# the nix store's), else `valgrind --tool=callgrind`. Every run checks the decoder's sum
# against the stream's.
#
# The consumer is generic, so the C compiler may inline `resume`: the out-of-line column
# of §5's table needs `Box(Dyn(Coroutine(R)))` (C-2) and is not measured here.
#
# Usage: YO=<yo-binary> [YO_STD=<std-dir>] [COUNT=50000000] [MEAN_COUNT=100000000]
#          [CCS="gcc clang"] [CHUNKS="1 16 256 4096 65536"] [RESULTS=<dir>]
#          scripts/bench-coroutines.sh
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
YO="${YO:-yo}"
COUNT="${COUNT:-50000000}"
MEAN_COUNT="${MEAN_COUNT:-100000000}"
CCS="${CCS:-gcc clang}"
CHUNKS="${CHUNKS:-1 16 256 4096 65536}"
if [ -n "${RESULTS:-}" ]; then
  OUT="${RESULTS}"
  mkdir -p "${OUT}"
else
  OUT="$(mktemp -d)"
  trap 'rm -rf "${OUT}"' EXIT
fi
std_args=()
[ -n "${YO_STD:-}" ] && std_args=(--std-path "${YO_STD}")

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
echo "compiler: $("${YO}" --version 2>&1 | head -1) at ${YO}; std: ${YO_STD:-bundled}; counter: ${counter} (user-space instructions); P bytes: ${COUNT}; M resumes: ${MEAN_COUNT}"

for cc in ${CCS}; do
  command -v "${cc}" >/dev/null 2>&1 || { echo "skipping ${cc}: not found"; continue; }
  "${YO}" compile "${HERE}/bench/coroutines.yo" "${std_args[@]}" --optimize 2 --cc "${cc}" --backend c --emit-c -o "${OUT}/bench-${cc}" > "${OUT}/build-${cc}.log" 2>&1 ||
    { echo "build with ${cc} failed: ${OUT}/build-${cc}.log" >&2; tail -30 "${OUT}/build-${cc}.log" >&2; exit 1; }
done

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
  if grep -q 'wrong' "${OUT}/run.out" || ! grep -q ' sum ' "${OUT}/run.out"; then echo CRASH; else echo "${n}"; fi
}
units() { sed -n 's/.* units \([0-9]*\) .*/\1/p' "${OUT}/run.out"; }
per_unit() { # <binary> <env...>
  local bin=$1 full base u
  shift
  base=$(instructions "${bin}" "$@" BENCH_CONSUME=0)
  full=$(instructions "${bin}" "$@")
  u=$(units)
  if [ "${base}" = CRASH ] || [ "${full}" = CRASH ] || [ -z "${u}" ]; then echo CRASH; return; fi
  awk "BEGIN { printf \"%.2f\", (${full} - ${base}) / ${u} }"
}
cell() { # <hand> <coro>
  case "$1$2" in *CRASH*) echo "$1/$2" ;; *) echo "$1/$2 = $(awk "BEGIN { printf \"%.2f\", $2 / $1 }")" ;; esac
}

echo
echo "== instructions per unit: hand / coro = coro ÷ hand"
printf '%-24s' workload
for cc in ${CCS}; do [ -x "${OUT}/bench-${cc}" ] && printf ' %28s' "${cc}"; done
printf '\n'
for k in ${CHUNKS}; do
  printf '%-24s' "P chunk ${k}"
  for cc in ${CCS}; do
    bin="${OUT}/bench-${cc}"
    [ -x "${bin}" ] || continue
    h=$(per_unit "${bin}" BENCH_W=1 BENCH_CORO=0 BENCH_COUNT="${COUNT}" BENCH_CHUNK="${k}")
    c=$(per_unit "${bin}" BENCH_W=1 BENCH_CORO=1 BENCH_COUNT="${COUNT}" BENCH_CHUNK="${k}")
    printf ' %28s' "$(cell "${h}" "${c}")"
  done
  printf '\n'
done
printf '%-24s' "M running mean"
for cc in ${CCS}; do
  bin="${OUT}/bench-${cc}"
  [ -x "${bin}" ] || continue
  h=$(per_unit "${bin}" BENCH_W=2 BENCH_CORO=0 BENCH_COUNT="${MEAN_COUNT}")
  c=$(per_unit "${bin}" BENCH_W=2 BENCH_CORO=1 BENCH_COUNT="${MEAN_COUNT}")
  printf ' %28s' "$(cell "${h}" "${c}")"
done
printf '\n'

echo
echo "== size_of each frame (bytes)"
for cc in ${CCS}; do
  [ -x "${OUT}/bench-${cc}" ] && { BENCH_SIZES=1 "${OUT}/bench-${cc}"; break; }
done
