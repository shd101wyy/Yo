#!/usr/bin/env bash
# What Lean's own automation makes of the checks that Yo's prover leaves open
# (plans/backlog/PROOF_KERNEL.md §11.8, first measurement).
#
#   git apply scripts/kernel-trial/ceiling/open-obligations.patch   # never committed: the JSON report names each check's
#   yo build --std-path ./std                                       # obligation, and an open one is written as a record
#   LEAN_HOME=<Lean 4.38.0-rc1> scripts/kernel-trial/ceiling/run.sh yo-out/<target>/bin/yo <file or directory> [processes]
#
# First with `hand.yo`, whose answers are written in it. TACTICS=bv_decide,bv_omega,simp_all,grind asks four tactics and not only the
# first; the last two take up to an hour for one goal. Leaves the answers and the count per check in ./ceiling/.
set -euo pipefail
here=$(cd "$(dirname "$0")/../../lean-slice" && pwd); ceiling=$(cd "$(dirname "$0")" && pwd)
yo=$(realpath "${1:?usage: run.sh <yo> <path> [processes]}"); path=${2:?usage: run.sh <yo> <path> [processes]}; n=${3:-1}
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
mkdir -p ceiling; out=$(realpath ceiling)
YO_BUILD_NO_CACHE=1 "$yo" check "$path" --std-path ./std --report --format json --proofs-to "$out/proofs.ndjson" > "$out/report.json" 2> "$out/said.txt" \
  || grep -q 'contracts:' "$out/said.txt" || { cat "$out/said.txt" >&2; exit 1; }
. "$here/toolchain.sh"
LEAN_PATH="$work/lib:$(lean --print-libdir)"; export LEAN_PATH GOALS="$out/proofs.ndjson" ONLY=open- TACTICS="${TACTICS:-bv_decide}"
(cd "$here" && lean -o "$work/lib/Check.olean" Check.lean)
for ((i = 0; i < n; i++)); do SHARD=$i/$n OUT="$out/answers-$i.txt" lean "$ceiling/Auto.lean" & done; wait
answers=(); for ((i = 0; i < n; i++)); do answers+=("$out/answers-$i.txt"); done
python3 -I "$ceiling/count.py" "$out/report.json" "$out/proofs.ndjson" "${answers[@]}"
