#!/usr/bin/env bash
# Lean's own kernel checks what Yo's kernel accepted (PROOF_KERNEL section 11.6, N5).
#
#   yo check <path>... --report --proofs-to <proofs.ndjson>
#   scripts/lean-slice/check-proofs.sh <proofs.ndjson>
#
# The constants the theorems name come from Lean's own compiled core and from `Yo/Lia.lean`,
# compiled here, and nothing of Yo's slice is read. Fails when a theorem is refused, and
# when the file has none.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
proofs=$(realpath "${1:?usage: check-proofs.sh <proofs.ndjson>}")
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
. "$here/toolchain.sh"
LEAN_PATH="$work/lib:$(lean --print-libdir)" lean --run "$here/Check.lean" "$proofs"
