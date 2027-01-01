#!/usr/bin/env bash
# The layout engine (src/layout/) against clang, for every target.
#
#   scripts/check-layout.sh <yo> [program.yo]
#
# Compiles the corpus (tests/layout/corpus.yo) once with YO_LAYOUT_CHECK=dump:
#   1. the emitted C, compiled for this machine and run: the assertions in it
#      say that what the C backend declared has the layout the engine computed;
#   2. one C unit per target, printed to stderr: clang --target=<triple> judges
#      it with no headers of the target installed, so the rules and the scalar
#      table of every supported target are checked here.
# A unit covers the types of this compile, laid out for the other target; that
# the C backend declares the same there is what the native legs of CI check.
set -euo pipefail
yo=${1:?usage: check-layout.sh <yo> [program.yo]}
here=$(cd "$(dirname "$0")/.." && pwd)
program=${2:-$here/tests/layout/corpus.yo}
out=$(mktemp -d "${TMPDIR:-/tmp}/check-layout.XXXXXX")
trap 'rm -rf "$out"' EXIT
# A nix-wrapped clang adds the host's flags, which another target rejects: name
# the unwrapped one (/nix/store/…-clang-21…/bin/clang).
clang=${CHECK_LAYOUT_CLANG:-clang}

if ! YO_LAYOUT_CHECK=dump "$yo" compile "$program" --std-path "$here/std" --cc clang -o "$out/corpus" 2> "$out/err"; then
  grep -v '^_Static_assert\|^typedef' "$out/err" | tail -60
  echo "check-layout: the corpus does not compile with its layout assertions" >&2
  exit 1
fi
"$out/corpus"

awk -v out="$out" '
  /^\/\/ layout unit / { n = $4; sub(/:$/, "", n); f = out "/" n ".c"; print n > (out "/targets") ; next }
  f && /^(typedef|_Static_assert|\/\/)/ { print > f; next }
  { f = "" }
' "$out/err"

fails=0
total=0
while read -r triple; do
  # LLVM spells MinGW and WASI its own way (src/target.yo, clang_triple).
  case $triple in
    *-pc-windows-gnu | *-pc-windows-gnullvm) llvm=${triple%%-*}-w64-mingw32 ;;
    wasm32-wasip1) llvm=wasm32-wasi ;;
    *) llvm=$triple ;;
  esac
  asserts=$(grep -c '^_Static_assert' "$out/$triple.c" || true)
  total=$((total + 1))
  if [ "$asserts" -lt 100 ]; then
    echo "FAIL $triple: only $asserts assertions"
    fails=$((fails + 1))
  elif "$clang" --target="$llvm" -std=c11 -fsyntax-only "$out/$triple.c" 2> "$out/log"; then
    echo "ok   $triple ($asserts assertions)"
  else
    echo "FAIL $triple"
    head -20 "$out/log"
    fails=$((fails + 1))
  fi
done < "$out/targets"
if [ "$total" -lt 13 ]; then
  echo "check-layout: only $total targets were printed" >&2
  exit 1
fi
exit $((fails > 0))
