# Every command of `yo` that compiles C, with `--cc clang` and with no `--cc`: the compiler that made something is the one expected.
# All that is made stands in one directory, which goes at the end.
yo=$YO_SELF_BIN
export YO_STD="$REPO_ROOT/std" YO_BUILD_NO_CACHE=1 RAN="$PWD/w/ran"
mkdir -p w/bin w/home
# A script that is found as <file>, notes <name> when it is asked to make a file, and runs <program>.
stand_in() {
  printf '#!/bin/sh\ncase " $* " in *" -o "*) echo %s >> "$RAN" ;; esac\nexec "%s" "$@"\n' "$2" "$3" > "$1"
  chmod +x "$1"
}
stand_in w/bin/clang clang "$(command -v clang)"
default=clang
if [ "$(uname)" = Linux ]; then
  default=bundled
  real=$("$yo" toolchain path) || exit 1
  mkdir -p w/toolchain/bin
  for f in "$real"/*; do [ "${f##*/}" = bin ] || ln -s "$f" w/toolchain/; done
  for f in "$real"/bin/*; do ln -s "$f" w/toolchain/bin/; done
  rm w/toolchain/bin/yo-cc
  stand_in w/toolchain/bin/yo-cc bundled "$real/bin/yo-cc"
  export YO_TOOLCHAIN_DIR="$PWD/w/toolchain"
fi
cp main.yo build.yo a.test.yo w/
cd w
export HOME="$PWD/home" PATH="$PWD/bin:$PATH"
bad=0
# expect <compiler> <yo's arguments>
expect() {
  want=$1; shift
  rm -rf "$RAN" yo-out home/.cache
  "$yo" "$@" > log.txt 2>&1 || { bad=1; echo "yo $*: failed"; cat log.txt; }
  got=$(sort -u "$RAN" 2>/dev/null | tr '\n' ' ')
  if [ "$got" = "$want " ]; then echo "ok: yo $*"; else bad=1; echo "WRONG: yo $*: ran '$got', not '$want'"; fi
}
for c in clang ''; do
  want=${c:-$default}
  expect "$want" compile main.yo -o app ${c:+--cc $c}
  expect "$want" compile main.yo -o app --optimize 2 ${c:+--cc $c}
  expect "$want" build ${c:+--cc $c}
  expect "$want" build test ${c:+--cc $c}
  expect "$want" test a.test.yo ${c:+--cc $c}
done
cd ..
rm -rf w
exit $bad
