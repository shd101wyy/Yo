#!/usr/bin/env bash
# What Lean's own automation makes of the obligations of std that Yo's prover leaves open
# (plans/backlog/PROOF_KERNEL.md §11.8, first measurement).
#
#   git apply scripts/kernel-trial/ceiling/open-obligations.patch     # not to be committed: an open obligation is
#   yo build --std-path ./std                                         # written as a theorem that is its own proof
#   YO_BUILD_NO_CACHE=1 yo-out/<target>/bin/yo check ./std --std-path ./std --report --proofs-to all.ndjson
#   LEAN_HOME=<Lean 4.38.0-rc1> TACTICS=bv_decide scripts/kernel-trial/ceiling/run.sh all.ndjson <processes>
#
# Without TACTICS it tries four; `simp_all` and `grind` take up to an hour for one goal. ONLY=Yo.Proved. asks for the
# proved ones too, which is the control. Prints the answers for each tactic, and leaves the lines in ./ceiling-<i>.txt.
set -euo pipefail
here=$(cd "$(dirname "$0")/../../lean-slice" && pwd); ceiling=$(cd "$(dirname "$0")" && pwd)
goals=$(realpath "${1:?usage: run.sh <proofs.ndjson> [processes]}"); n=${2:-1}
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
. "$here/toolchain.sh"
LEAN_PATH="$work/lib:$(lean --print-libdir)"; export LEAN_PATH GOALS="$goals" ONLY="${ONLY:-open-}"
(cd "$here" && lean -o "$work/lib/Check.olean" Check.lean)
for ((i = 0; i < n; i++)); do SHARD=$i/$n OUT=ceiling-$i.txt lean "$ceiling/Auto.lean" & done; wait
sort -u -t"$(printf '\t')" -k1,1 ceiling-*.txt | awk -F'\t' '{ for (i = 2; i < NF; i += 5) { r = $(i + 1); sub(/^no:.*/, "no", r); c[$i " " r]++ } } END { for (k in c) print c[k], k }' | sort -k2
