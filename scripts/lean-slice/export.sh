#!/usr/bin/env bash
# The full export under the slice of Lean core that `src/verifier/lean/` proves on, as
# `yo kernel check` reads it, with every proof (`reduce.py` makes the slice of it):
# `Yo/Lia.lean` (the checker of the search's certificates, and the proof
# that it is sound) and every declaration of Lean core that it reaches.
#
#   scripts/lean-slice/export.sh <out.ndjson>
#
# LEAN_HOME names an unpacked Lean toolchain of the version below; without it the
# archive is fetched and must have the sha256 below. The export must have the
# sha256 recorded in `lia.sha256`; after a change to `Yo/Lia.lean` write the new one
# there with `--record`, and publish it (`.github/instructions/testing.instructions.md`):
# `fetch.sh` is how CI gets it. Nothing here is trusted: the kernel checks the export, and
# a proposition proved from it is one the kernel computed itself.
set -euo pipefail
VERSION=4.38.0-rc1
ARCHIVE=lean-$VERSION-linux.tar.zst
URL=https://github.com/leanprover/lean4/releases/download/v$VERSION/$ARCHIVE
SHA256=c16c21c370fc7a2ac176bf63413354be151503eaa39f3d888bdd39472a92054c
# What a proof term names of Yo/Lia.lean besides its data types.
ROOTS=(Yo.Lia.prove Yo.Lia.dcons Yo.Lia.dnil Yo.Lia.pcons Yo.Lia.pnil)

here=$(cd "$(dirname "$0")" && pwd)
record=0
if [ "${1:-}" = --record ]; then record=1; shift; fi
out=${1:?usage: export.sh [--record] <out.ndjson>}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
if [ -z "${LEAN_HOME:-}" ]; then
  command -v zstd > /dev/null || { echo "need zstd to unpack $ARCHIVE" >&2; exit 1; }
  curl -fsSL --retry 3 -o "$work/$ARCHIVE" "$URL"
  echo "$SHA256  $work/$ARCHIVE" | sha256sum -c - >&2
  mkdir "$work/lean"
  tar --zstd -xf "$work/$ARCHIVE" -C "$work/lean" --strip-components=1
  LEAN_HOME=$work/lean
fi
export PATH="$LEAN_HOME/bin:$PATH"   # leanexport calls `lean`
found=$(lean --version)
case "$found" in *"version $VERSION,"*) ;; *) echo "need Lean $VERSION, found: $found" >&2; exit 1 ;; esac
mkdir -p "$work/lib/Yo"
# From its directory: the names of private lemmas hold the path as it is given.
(cd "$here" && lean -o "$work/lib/Yo/Lia.olean" Yo/Lia.lean)
LEAN_PATH="$work/lib:$(lean --print-libdir)" leanexport Yo.Lia -- "${ROOTS[@]}" > "$out"
got=$(sha256sum "$out" | cut -d' ' -f1)
if [ $record = 1 ]; then
  echo "$got" > "$here/lia.sha256"
elif [ "$got" != "$(cat "$here/lia.sha256")" ]; then
  echo "the export has sha256 $got, and lia.sha256 records $(cat "$here/lia.sha256")" >&2
  exit 1
fi
echo "$out: $(wc -c < "$out") bytes, sha256 $got"
