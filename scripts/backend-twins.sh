#!/usr/bin/env bash
# backend-twins.sh <yo> <directory>
#
# The compiler built through LLVM and <yo>, which was built through C from the same sources, are one program
# (plans/backlog/LLVM_BACKEND.md §7.1, OL5 and OL6). Four emissions of src/main.yo, one after the other:
#   yo-ll   built by <yo> with YO_BACKEND=auto. The chunks and the IR of that build stay.
#   OL6     yo-ll writes the same chunks and the same IR: stages 2 and 3 of the fixpoint through LLVM.
#   OL5     <yo> and yo-ll write the same C, with the C backend.
# An emission takes about 5 GB and, on a CI runner, 25 minutes. YO_BACKEND_ASKED=llvm: no function may stay in C.
# EXIT: 0 when all is the same.
set -uo pipefail
YO=$(realpath "${1:?usage: backend-twins.sh <yo> <directory>}")
OUT=${2:?a directory for the results}
mkdir -p "$OUT/ll2" "$OUT/ll3" "$OUT/c2" "$OUT/c3"
OUT=$(realpath "$OUT")
cd "$(dirname "$0")/.."
export YO_MAIN_STACK_MB=${YO_MAIN_STACK_MB:-4096}
B=${YO_BACKEND_ASKED:-auto}
CC=${CC:-clang}
emit() { # emit <log> <yo> <backend> <option …>
  local log=$1 yo=$2 backend=$3
  shift 3
  local t=$SECONDS
  YO_BACKEND=$backend YO_EMIT_REPORT=1 "$yo" compile src/main.yo --std-path ./std --optimize 2 "$@" > "$log" 2>&1
  local rc=$?
  echo "$(basename "$log" .log): rc $rc, $((SECONDS - t)) s, $(grep '^\[emit\] llvm: printed [0-9]* of' "$log")"
  return $rc
}
red=0
same() { # same <what> <a> <b>
  if cmp -s "$2" "$3"; then echo "SAME $1"; else
    echo "::error::DIFFERENT $1"
    diff "$2" "$3" | head -6 | cut -c1-300
    red=1
  fi
}
emit "$OUT/c2.log" "$YO" c --emit-c-to "$OUT/c2/yo.c" --skip-c-compiler || red=1
emit "$OUT/ll2.log" "$YO" "$B" --cc "$CC" -o "$OUT/ll2/yo" || red=1
L=$OUT/ll2/yo
[ -x "$L" ] || L=$L.exe
"$L" --version || { grep -m5 -A5 '^error' "$OUT/ll2.log"; echo "::error::the compiler built through LLVM does not run"; exit 1; }
emit "$OUT/c3.log" "$L" c --emit-c-to "$OUT/c3/yo.c" --skip-c-compiler || red=1
emit "$OUT/ll3.log" "$L" "$B" --cc "$CC" --skip-c-compiler -o "$OUT/ll3/yo" || red=1
same "C of the compiler, by the two twins (OL5)" "$OUT/c2/yo.c" "$OUT/c3/yo.c"
n=0
for f in "$OUT"/ll2/*_ir*.ll "$OUT"/ll2/*_chunk[0-9]*.c "$OUT"/ll2/*_chunk_headers.c; do
  [ -e "$f" ] || continue
  n=$((n + 1))
  # A `#line` of a chunk names the file it is written as, which is in another directory (Windows: `\\ll2\\`).
  sed -E 's#[/\\]+ll2[/\\]+#/ll/#' "$f" > "$OUT/a"
  sed -E 's#[/\\]+ll3[/\\]+#/ll/#' "$OUT/ll3/$(basename "$f")" > "$OUT/b"
  same "$(basename "$f") of stages 2 and 3 (OL6)" "$OUT/a" "$OUT/b"
done
[ $n -ge 2 ] || { echo "::error::the build through LLVM left $n files to compare"; red=1; }
exit $red
