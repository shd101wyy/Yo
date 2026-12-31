#!/usr/bin/env bash
# check-yo-libraries.sh <yo>
#
# Two static libraries and the program that links them, each with its own copy of the same functions of std, built
# through LLVM and through C (plans/backlog/LLVM_BACKEND.md §3.11). The CLI case that has the fixture runs on Linux
# alone; the native jobs of backend-llvm.yml run this.
set -euo pipefail
YO=$(realpath "${1:?usage: check-yo-libraries.sh <yo>}")
ROOT=$(cd "$(dirname "$0")/.." && pwd)
D=$(mktemp -d)
trap 'rm -rf "$D"' EXIT
export YO_STD="$ROOT/std"
for backend in llvm c; do
  cp -r "$ROOT/tests/cli-cases/backend-llvm-links-two-yo-libraries/fixture" "$D/$backend"
  (cd "$D/$backend" && "$YO" build run --backend "$backend" --cc clang > said.txt 2>&1) || { cat "$D/$backend/said.txt"; exit 1; }
  tr -d '\r' < "$D/$backend/said.txt" | grep -E '^(first|second|app): ' > "$D/$backend.txt"
done
cat "$D/llvm.txt"
[ "$(wc -l < "$D/llvm.txt")" -eq 4 ]
diff "$D/c.txt" "$D/llvm.txt"
