#!/usr/bin/env bash
# count-llvm-left.sh <yo> <output directory> [file …]
#
# What the LLVM printer leaves to C, by reason, over the language suite and the
# tests of std (plans/backlog/LLVM_BACKEND.md §7.5). Every file is emitted with
# YO_BACKEND=auto and nothing is compiled: a `clang` in front of the real one
# answers the compiler's questions and refuses to compile. The suite takes about
# half an hour and 4 GB. The files are emitted 16 to a program, and one by one
# where they do not evaluate together, so a function of std counts once for each
# program that has it. A run that was stopped goes on where it was when it gets
# the same compiler and output directory; for a new count, remove the directory.
set -euo pipefail
YO=$(realpath "${1:?usage: count-llvm-left.sh <yo> <output directory> [file …]}")
OUT=$(realpath -m "${2:?an output directory}")
shift 2
cd "$(dirname "$0")/.."
mkdir -p "$OUT/bin"
CLANG=$(command -v clang)
cat > "$OUT/bin/clang" <<S
#!/usr/bin/env bash
case " \$* " in
  *" -emit-llvm "* | *" -E "* | *" --version "* | *" -print-"* | *" -dumpmachine "*) exec "$CLANG" "\$@" ;;
esac
exit 1
S
chmod +x "$OUT/bin/clang"
if [ $# -gt 0 ]; then
  printf '%s\n' "$@"
else
  find tests -name '*.test.yo' -not -path 'tests/internal/*' -not -path 'tests/cli-cases/*'
  grep -l '^test(' $(find std -name '*.yo')
fi | sort -u > "$OUT/files"
rm -f "$OUT"/group.*
split -d -a 3 -l 16 "$OUT/files" "$OUT/group."
emit() { # emit <log> <file …>: 0 when the program was emitted
  local log=$1
  shift
  PATH="$OUT/bin:$PATH" YO_BACKEND=auto YO_EMIT_REPORT=1 YO_MAIN_STACK_MB=4096 "$YO" test "$@" --cc clang --together --std-path ./std --parallel 1 -v --compile-timeout-ms 7200000 > "$log" 2>&1 || true
  grep -q '^\[emit\] llvm: printed [0-9]* of ' "$log"
}
for group in "$OUT"/group.*; do
  [ -e "$OUT/${group##*.}.done" ] && continue
  mapfile -t files < "$group"
  if emit "$OUT/${group##*.}.log" "${files[@]}"; then
    touch "$OUT/${group##*.}.done"
    continue
  fi
  rm "$OUT/${group##*.}.log"
  for i in "${!files[@]}"; do
    one="$OUT/${group##*.}.$i.log"
    if ! emit "$one" "${files[$i]}"; then
      mv "$one" "${one%.log}.failed"
      echo "not emitted: ${files[$i]}"
    fi
  done
  touch "$OUT/${group##*.}.done"
done
python3 -I scripts/llvm-ledger.py "$OUT"
