#!/usr/bin/env bash
# The Io interface's guard rails in std (plans/reference/ALLOCATION_FREE_ASYNC.md
# §4, plans/reference/IO_INTERFACE_AND_STD_RUNTIME.md §3). The allocation-free
# async plan later starts every operation in a slot its caller owns (AFA-8),
# which rewrites `std/sys` and the two files named below; these rails keep
# every other std file out of that rewrite. A grep gate, no binary needed.
#
#   1. `io.vtable.*.<op>(...)` is called only in `std/sys/`.
#   2. `IoFuture` is named, outside comments, only in the prelude (which
#      declares it and the `IoVTable`), in `std/sys/`, and in the two files
#      that build join waits and parks today: `std/async/index.yo` and
#      `std/async/waker.yo`.
#   3. No `std/sys` function returns an `IoFuture`. Every `IoVTable`
#      operation starts in an `IoOp` of the frame that awaits it and hands
#      back nothing (AFA-9 Generation B), and every `std/sys` operation is a
#      cold future around one (`Impl(Future(i32))`, submitted when it is
#      awaited), so no operation is a value a caller could bind and await
#      later. A function returning `IoFuture` would bring that value back.
#
# Usage (from anywhere in the repository): bash scripts/check-io-guard-rails.sh

set -uo pipefail
cd "$(git rev-parse --show-toplevel)" || exit 2

EXEMPT_RE='^std/(sys/|prelude\.yo:|async/index\.yo:|async/waker\.yo:)'
fail=0

# Strip `//` comments (line and doc comments) before matching. The patterns
# below never contain `//`.
code_lines() {
  # $1: a grep -E pattern; prints file:line:code for std/**.yo outside comments.
  git grep -nE "$1" -- 'std/*.yo' 'std/**/*.yo' | sed -E 's|^([^:]*:[^:]*:)(.*)$|\1\2|; s|//.*||' | grep -E "^[^:]*:[^:]*:.*($1)" || true
}

# 1. Calls through an Io's table: `vtable.*.<label>(` for a label of the
# prelude's `IoVTable` (an `Allocator`'s table has other labels).
io_labels=$(awk '/^IoVTable :: struct\(/ { on = 1; next } on && /^\);/ { exit } on && /^  [a-z_]+ : \(fn/ { sub(/^  /, ""); sub(/ :.*/, ""); print }' std/prelude.yo | paste -sd '|')
if [ -z "$io_labels" ]; then
  echo "::error::found no IoVTable field in std/prelude.yo; the gate is broken"
  exit 1
fi
hits=$(code_lines "vtable\.\*\.($io_labels)\(" | grep -vE '^std/sys/' || true)
if [ -n "$hits" ]; then
  echo "::error::io.vtable.*.<op> outside std/sys (ALLOCATION_FREE_ASYNC.md §4, rail 1):"
  echo "$hits"
  fail=1
fi

# 2. IoFuture outside its four homes.
hits=$(code_lines '\bIoFuture\b' | grep -vE "$EXEMPT_RE" || true)
if [ -n "$hits" ]; then
  echo "::error::IoFuture named outside std/sys, the prelude, std/async/index.yo and std/async/waker.yo (rail 1):"
  echo "$hits"
  fail=1
fi

# 3. No std/sys function returns an IoFuture (a signature may span lines, so
# the name is the last `name :: (` seen).
mapfile -t op_rows < <(
  for f in std/sys/*.yo; do
    awk -v file="$f" '
      /^[A-Za-z_][A-Za-z0-9_]* :: \(/ { name = $1 }
      /-> IoFuture\)/ { if (name != "") { print file " " name; name = "" } }
    ' "$f"
  done | sort -u
)
if [ "${#op_rows[@]}" -ne 0 ]; then
  echo "::error::a std/sys function returns an IoFuture; an operation starts in an IoOp of the frame that awaits it (ALLOCATION_FREE_ASYNC.md AFA-9, rail 3):"
  printf '%s\n' "${op_rows[@]}"
  fail=1
fi

if [ "$fail" -ne 0 ]; then
  exit 1
fi
echo "io guard rails: OK"
