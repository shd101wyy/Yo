#!/usr/bin/env bash
# The full export under the slice of Lean core that `src/verifier/lean/` proves on, as
# `yo kernel check` reads it, with every proof (`reduce.py` makes the slice of it):
# `Yo/Lia.lean` (the checker of the search's certificates, and the proof
# that it is sound) and every declaration of Lean core that it reaches.
#
#   scripts/lean-slice/export.sh <out.ndjson>
#
# `toolchain.sh` says which Lean. The export must have the
# sha256 recorded in `lia.sha256`; after a change to `Yo/Lia.lean` write the new one
# there with `--record`, and publish it (`.github/instructions/testing.instructions.md`):
# `fetch.sh` is how CI gets it. Nothing here is trusted: the kernel checks the export, and
# a proposition proved from it is one the kernel computed itself.
set -euo pipefail
# What a proof term names of Yo/Lia.lean besides its data types.
ROOTS=(Yo.Lia.prove Yo.Lia.dcons Yo.Lia.dnil Yo.Lia.pcons Yo.Lia.pnil)

here=$(cd "$(dirname "$0")" && pwd)
record=0
if [ "${1:-}" = --record ]; then record=1; shift; fi
out=${1:?usage: export.sh [--record] <out.ndjson>}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
. "$here/toolchain.sh"
LEAN_PATH="$work/lib:$(lean --print-libdir)" leanexport Yo.Lia -- "${ROOTS[@]}" > "$out"
got=$(sha256sum "$out" | cut -d' ' -f1)
if [ $record = 1 ]; then
  echo "$got" > "$here/lia.sha256"
elif [ "$got" != "$(cat "$here/lia.sha256")" ]; then
  echo "the export has sha256 $got, and lia.sha256 records $(cat "$here/lia.sha256")" >&2
  exit 1
fi
echo "$out: $(wc -c < "$out") bytes, sha256 $got"
