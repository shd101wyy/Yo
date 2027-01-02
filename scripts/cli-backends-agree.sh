#!/usr/bin/env bash
# cli-backends-agree.sh <I/N> [backend]
#
# The CLI cases on a system whose goldens nobody recorded, as Windows (plans/backlog/LLVM_BACKEND.md §7.2, item 1): what
# a case says there through C is recorded, in the checkout, and <backend> (llvm) has to say the same. A case that does
# not is run through C again: one that then differs from its own record says something else each time, and is only
# named, and so are the three about the choice of a backend, which say another thing through each. YO_SELF_BIN is the compiler, as for cli-diff-test.sh.
# EXIT: 0 when no case differs for the backend.
set -uo pipefail
shard=${1:?usage: cli-backends-agree.sh <I/N> [backend]}
backend=${2:-llvm}
here=$(cd "$(dirname "$0")" && pwd)
export YO_BACKEND=c
dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT
"$here/cli-diff-test.sh" --record --shard "$shard" > "$dir/record.txt" 2>&1
grep '^RECORDED ' "$dir/record.txt" || { tail -20 "$dir/record.txt"; exit 1; }
# Two backends that fail alike agree: how this system differs from the goldens is there to be read.
if [ -d logs ]; then git diff --no-color -- "$here/../tests/cli-cases" > "logs/goldens-${shard%/*}.log"; fi
# One that the harness refuses to record keeps the golden it has.
grep -E '^  (GOLDEN-DIFF|NO-GOLDEN|FRAMING) ' "$dir/record.txt" | sed 's/^/not recorded:/'
YO_BACKEND=$backend "$here/cli-diff-test.sh" --shard "$shard" > "$dir/ir.txt" 2>&1
grep '^PASS ' "$dir/ir.txt" | sed "s/^/through $backend, against C here: /" | grep . || { tail -20 "$dir/ir.txt"; exit 1; }
mapfile -t differ < <(sed -nE 's/^  (GOLDEN-DIFF|NO-GOLDEN|FRAMING) +([^ ]+) .*/\2/p' "$dir/ir.txt")
[ ${#differ[@]} = 0 ] && exit 0
"$here/cli-diff-test.sh" "${differ[@]}" > "$dir/again.txt" 2>&1
r=0
for name in "${differ[@]}"; do
  if [[ $name == backend-of-a-build-step || $name == backend-llvm-refuses-what-it-cannot-do || $name == backend-llvm-needs-a-compiler-that-reads-ir ]]; then
    echo "::warning::$name is about the choice of a backend: read how it differs"
  elif grep -qE "^  (GOLDEN-DIFF|NO-GOLDEN|FRAMING) +$name " "$dir/again.txt"; then
    echo "::warning::$name differs through C too"
    awk -v n="$name" '/^── / {on = ($3 == n)} on' "$dir/again.txt"
    continue
  else
    r=1
    echo "::error::$name differs through $backend"
  fi
  awk -v n="$name" '/^── / {on = ($3 == n)} on' "$dir/ir.txt"
done
exit $r
