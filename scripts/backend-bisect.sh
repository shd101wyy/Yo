#!/usr/bin/env bash
# backend-bisect.sh <command …>
#
# Find the function that is wrong as LLVM IR (plans/backlog/LLVM_BACKEND.md §7.4). The command compiles a program with
# YO_BACKEND=auto, which this script sets, and runs it: 0 when the program is right. The functions whose name hashes
# into a range go through C (YO_BACKEND_C), and the range is halved until one function is left.
#   scripts/backend-bisect.sh sh -c 'yo compile a.yo -o a && ./a'
# EXIT: 0 and the function; 1 when it takes two at once; 2 when the program is right as IR or wrong as C.
set -uo pipefail
[ $# -gt 0 ] || { sed -n '2,9p' "$0"; exit 2; }
export YO_BACKEND=auto YO_EMIT_REPORT=1
log=$(mktemp)
trap 'rm -f "$log"' EXIT
right() { # right <from> <to>: the program is right when these functions go through C
  local range=$1-$2
  YO_BACKEND_C=$range "${command[@]}" > "$log" 2>&1
}
command=("$@")
left() { grep -o 'YO_BACKEND_C asks for .* in C' "$log" | sort -u; }
right 0 0 && { echo "the program is right with every function as IR"; exit 2; }
right 0 65536 || { echo "the program is wrong through C too"; tail -5 "$log"; exit 2; }
low=0 high=65536
while [ "$(left | wc -l)" -gt 1 ]; do
  mid=$(((low + high) / 2))
  if right $low $mid; then high=$mid; elif right $mid $high; then low=$mid; else
    echo "it takes two functions at once, from $low-$mid and $mid-$high"
    exit 1
  fi
  echo "$low-$high: $(left | wc -l) functions"
done
right $low $high
left
