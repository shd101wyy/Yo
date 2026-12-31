#!/usr/bin/env bash
# check-debug-info.sh <yo> [clang|zig]
#
# What a debugger and a sanitizer say of a program whose functions are LLVM IR (plans/backlog/LLVM_BACKEND.md §7.2,
# item 4): a breakpoint on a Yo line, the callers with their Yo names and lines, named locals with their values, in a
# plain function, a closure, a generator and a task; and a report of AddressSanitizer with Yo positions (the names in
# it are the object file's symbols, as with C). gdb where there is one, else lldb.
#   DEBUGGER=lldb        lldb, where there is a gdb too
#   DEBUGGER=cdb         Microsoft's debugger, of the Windows SDK
#   SANITIZE=no          no AddressSanitizer: there is none for Windows on arm64
#   YO_BACKEND_ASKED=c   how the C backend does, which is not expected to pass
set -uo pipefail
YO=$(realpath "${1:?usage: check-debug-info.sh <yo> [compiler]}")
CC=${2:-clang}
STD=$(cd "$(dirname "$0")/.." && pwd)/std
D=$(mktemp -d)
trap 'rm -rf "$D"' EXIT
cp "$(dirname "$0")"/debug-info/*.yo "$D/"
cd "$D"
red=0
want() { # want <what> <file> <text …>
  local what=$1 file=$2
  shift 2
  for t in "$@"; do
    if grep -qF -- "$t" "$file"; then echo "ok   $what: $t"; else
      echo "MISS $what: $t"
      red=1
    fi
  done
}
YO_BACKEND=${YO_BACKEND_ASKED:-llvm} "$YO" compile shown.yo --std-path "$STD" --cc "$CC" -g -o shown > c.log 2>&1 || { cat c.log; exit 1; }
if [ "${DEBUGGER:-gdb}" = gdb ] && command -v gdb > /dev/null; then
  gdb -q -batch -ex "break shown.yo:9" -ex "break shown.yo:16" -ex "break shown.yo:25" -ex "break shown.yo:38" -ex run \
    -ex bt -ex "p *at" -ex "info locals" -ex up -ex "p at.y" \
    -ex c -ex "p more" -ex "p inside" -ex "bt 3" -ex c -ex "p i" -ex "delete 3" -ex c -ex "p before" -ex "bt 2" ./shown > d.log 2>&1
  want gdb d.log "scaled (at=0x" "by=5) at" "shown.yo:9" "= {x = 3, y = 4}" "sum = 7" "main (" "shown.yo:32" "= 4" \
    "shown.yo:16" "= 8" "= 16" "in twice (base=8)" "in main (" "shown.yo:25" "= 0" "shown.yo:38" "= 41"
elif [ "${DEBUGGER:-}" = cdb ]; then
  command -v cdb > /dev/null || { echo "no cdb: it is in the Windows SDK's Debugging Tools"; ls "/c/Program Files (x86)/Windows Kits/10/Debuggers"; exit 1; }
  # cdb takes no line that has code in several places: it names them, and the first is where the line begins.
  printf '%s\n' 'bu `shown.yo:25`' 'bu `shown.yo:38`' q > places.txt
  cdb -lines -y . -cf places.txt ./shown.exe > places.log 2>&1
  place() { sed -n "/shown.yo:$1/,/Ambiguous/s/^Matched: \\([^ ]*\\) .*/\\1/p" places.log | head -1 | grep . || echo "\`shown.yo:$1\`"; }
  # A stop prints no line, so each one asks for the callers; `dx` reads through the address that a frame has of a local.
  printf '%s\n' 'bu `shown.yo:9`' 'bu `shown.yo:16`' "bu $(place 25)" "bu $(place 38)" g kn dv 'dx *at' g kn dv g kn dv 'dx i' 'bc 2' g kn dv 'dx before' q > cdb.txt
  cdb -lines -y . -cf cdb.txt ./shown.exe > d.log 2>&1
  tr -s ' ' < d.log > cdb.log
  want cdb cdb.log "shown.yo @ 9" "by = 0n5" "sum = 0n7" "shown.yo @ 32" "shown.yo @ 16" "more = 0n8" "inside = 0n16" "shown.yo @ 25" "i : 0 [" \
    "shown.yo @ 38" "before : 41 ["
else
  lldb -b -o "b shown.yo:9" -o "b shown.yo:16" -o "b shown.yo:25" -o "b shown.yo:38" -o run -o bt -o "frame variable by sum" \
    -o c -o "frame variable more inside" -o c -o "frame variable i" -o "breakpoint delete 3" -o c -o "frame variable before" ./shown > d.log 2>&1
  want lldb d.log "shown.yo:9" "by = 5" "sum = 7" "shown.yo:32" "shown.yo:16" "more = 8" "inside = 16" "shown.yo:25" "i = 0" "shown.yo:38" "before = 41"
fi
[ $red = 0 ] || cat d.log
if [ "$CC" != zig ] && [ "${SANITIZE:-yes}" = yes ]; then
  YO_BACKEND=${YO_BACKEND_ASKED:-llvm} "$YO" compile freed.yo --std-path "$STD" --cc "$CC" -g --sanitize address -o freed > c.log 2>&1 || { cat c.log; exit 1; }
  ./freed > a.log 2>&1
  want "a use after free" a.log "heap-use-after-free" "freed.yo:5" "freed.yo:15" "freed.yo:14"
  [ $red = 0 ] || cat a.log
fi
exit $red
