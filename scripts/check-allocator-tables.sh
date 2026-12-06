#!/usr/bin/env bash
# An `Allocator` is built through a door, not a hand-written table
# (plans/backlog/ZIG_STYLE_ALLOCATORS.md §8.3 T6): an implementor writes an
# `AllocOps` impl and gets its value from `Allocator.from(&STATE)` or
# `Allocator.from_raw(p)`. An `AllocatorVTable(` literal stays legal in a file
# with the pragma, but in std/ and tests/ it appears only in:
#
#   - std/allocator.yo: the global allocator's table, whose shape codegen
#     reads, and the doors' generic table (one per implementor);
#   - tests/fixtures/counting-allocator.yo: the one test of the raw literal
#     (ALLOCATOR_PLACEMENT.md §11.1's address-as-ctx allocator).
#
# A grep gate, no binary needed. Usage: bash scripts/check-allocator-tables.sh

set -uo pipefail
cd "$(git rev-parse --show-toplevel)" || exit 2

ALLOWED_RE='^(std/allocator\.yo|tests/fixtures/counting-allocator\.yo):'

# Strip `//` comments (line and doc comments) before matching.
hits=$(git grep -nE '\bAllocatorVTable\(' -- 'std' 'tests' | sed -E 's|//.*||' | grep -E 'AllocatorVTable\(' | grep -vE "$ALLOWED_RE" || true)
if [ -n "$hits" ]; then
  echo "$hits"
  echo "::error::a hand-written AllocatorVTable literal outside its two homes. Implement AllocOps on the allocator's state and build the value with Allocator.from(&STATE) (a static state) or Allocator.from_raw(p) (plans/backlog/ZIG_STYLE_ALLOCATORS.md §8)."
  exit 1
fi
echo "allocator tables: every Allocator in std/ and tests/ comes from a door"
