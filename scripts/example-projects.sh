#!/bin/bash
# example-projects.sh <yo> <directory> [backend ...]: the example projects of README.md, each built and tested through each
# backend (llvm and c when none is named) with this tree's std. They are cloned into <directory> when they are not there.
# Exit 1 when one does not build or a test of it fails.
#
# raylib-yo and tetris-yo need raylib where pkg-config finds it. EXAMPLES="a b" takes some of them. TEST_OPTIONS are more
# options of `yo test`: --disable-sanitize on Windows arm64, where LLVM has no sanitizer runtime. PROJECT_CC is a --cc.
set -u
[ $# -ge 2 ] || { echo "usage: example-projects.sh <yo> <directory> [backend ...]"; exit 2; }
root=$(cd "$(dirname "$0")/.." && pwd); std=$root/std
command -v cygpath > /dev/null && std=$(cygpath -m "$std")
yo=$(cd "$(dirname "$1")" && pwd)/$(basename "$1"); mkdir -p "$2"; dir=$(cd "$2" && pwd); shift 2
[ $# -gt 0 ] || set -- llvm c
# A project may name an older Yo in its yo.toml: this one builds it.
export YO_VERSION_DISPATCHED=1 GIT_TERMINAL_PROMPT=0
logs=$dir/logs; mkdir -p "$logs"; failed=0
run() { # <name of the log> <command ...>
  local log=$logs/$1.log rc; shift
  "$@" > "$log" 2>&1 < /dev/null; rc=$?
  echo "$(basename "$log" .log): rc=$rc $(grep -aE '^[0-9]+ (passed|failed)' "$log" | tr '\n' ' ')"
  [ $rc = 0 ] || { failed=1; tail -40 "$log"; }
  return $rc
}
# macOS has bash 3.2, where "${cc[@]}" of an empty list is an unbound variable.
cc=(${PROJECT_CC:+--cc "$PROJECT_CC"})
for p in ${EXAMPLES:-http-server-demo-yo markdown-it-yo markdown-yo raylib-yo tetris-yo}; do
  for wait in 20 60 0; do
    [ -d "$dir/$p" ] || git clone -q --depth 1 "https://github.com/shd101wyy/$p" "$dir/$p" || sleep $wait
  done
  [ -d "$dir/$p" ] || { failed=1; continue; }
  cd "$dir/$p" || exit 2
  run "$p-install" "$yo" install || continue
  # The `install` step of tetris-yo builds it for the web too, with emcc.
  step=; [ "$p" = tetris-yo ] && step=install_native
  for b in "$@"; do
    rm -rf yo-out
    run "$p-build-$b" "$yo" build $step --std-path "$std" --backend "$b" ${cc[@]+"${cc[@]}"} || continue
    [ ! -d tests ] || run "$p-test-$b" "$yo" test ./tests --std-path "$std" --backend "$b" ${cc[@]+"${cc[@]}"} --parallel 1 ${TEST_OPTIONS:-}
  done
done
exit $failed
