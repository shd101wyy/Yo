#!/usr/bin/env bash
# Fails unless the standard library directory <std> has the slice of Lean core that the
# compiler of <slice.yo> (default: this tree's) opens. A compiler with another file, or
# with none, proves nothing and says so; it still compiles, so no other test sees it.
#
#   scripts/lean-slice/check-bundle.sh <std> [<slice.yo>]
set -euo pipefail
std=${1:?usage: check-bundle.sh <std> [<slice.yo>]}
src=${2:-$(cd "$(dirname "$0")/../.." && pwd)/src/verifier/lean/slice.yo}
want=$(sed -n 's/^SLICE_SHA256 :: "\([0-9a-f]\{64\}\)";$/\1/p' "$src")
[ -n "$want" ] || { echo "::error::$src names no SLICE_SHA256" >&2; exit 1; }
file=$std/spec/lean-slice.ndjson
[ -f "$file" ] || { echo "::error::$file is missing" >&2; exit 1; }
got=$({ sha256sum < "$file" 2> /dev/null || shasum -a 256 < "$file"; } | cut -d' ' -f1)
[ "$got" = "$want" ] || { echo "::error::$file has sha256 $got, and the compiler wants $want" >&2; exit 1; }
echo "$file is the slice the compiler was built for"
