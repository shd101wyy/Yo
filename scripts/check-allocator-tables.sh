#!/usr/bin/env bash
# An `Allocator` is built through a door, not a hand-written table
# (plans/backlog/ZIG_STYLE_ALLOCATORS.md §8.3 T6): an implementor writes an
# `AllocOps` impl and gets its value from `Allocator.from(&STATE)` or
# `Allocator.from_raw(p)`. The two words of an `Allocator` are private to std, so
# a hand-written table has no way in; in std/ and tests/ an `AllocatorVTable(`
# literal appears only in std/allocator.yo: the global allocator's table, whose
# shape codegen reads, and the doors' generic table (one per implementor).
#
# A grep gate, no binary needed. Usage: bash scripts/check-allocator-tables.sh

set -uo pipefail
cd "$(git rev-parse --show-toplevel)" || exit 2

ALLOWED_RE='^std/allocator\.yo:'

# Strip `//` comments (line and doc comments) before matching.
hits=$(git grep -nE '\bAllocatorVTable\(' -- 'std' 'tests' | sed -E 's|//.*||' | grep -E 'AllocatorVTable\(' | grep -vE "$ALLOWED_RE" || true)
if [ -n "$hits" ]; then
  echo "$hits"
  echo "::error::a hand-written AllocatorVTable literal outside std/allocator.yo. Implement AllocOps on the allocator's state and build the value with Allocator.from(&STATE) (a static state) or Allocator.from_raw(p) (plans/backlog/ZIG_STYLE_ALLOCATORS.md §8)."
  exit 1
fi
echo "allocator tables: every Allocator in std/ and tests/ comes from a door"
