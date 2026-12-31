#!/bin/sh
# check-std-image-flags.sh <compiler> <image that a compile wrote> [std] : which options of `yo` use the image of std.
#
# A `key` in src/module-variables.tsv makes an image good for one value of an option. An option that evaluation does
# not read and that stands there all the same changes no output: every command with it evaluates std again, at ten to
# sixteen times the instructions (`-g`, which every `yo build` passes). So each option that people use has a line here,
# and one that refuses the image has its reason. A POSIX shell, because CI runs it on Alpine too; without a C compiler
# it leaves out `yo test`, `yo build` and the LLVM backend, which asks clang for the types of C headers.
set -u
Y=$1 IMAGE=$2 STD=${3:-std}
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
case $Y in /*) ;; *) Y=$PWD/$Y ;; esac
case $IMAGE in /*) ;; *) IMAGE=$PWD/$IMAGE ;; esac
case $STD in /*) ;; *) STD=$PWD/$STD ;; esac
unset YO_IMAGE_WRITE YO_STD
export YO_MAIN_STACK_MB="${YO_MAIN_STACK_MB:-4096}" YO_BUILD_NO_CACHE=1 YO_IMAGE_VERBOSE=1 YO_IMAGE="$IMAGE"
fail=0 n=0
bad() { echo "FAIL $*"; fail=1; }
mkdir -p "$T/b/src" "$T/b/tests"
cd "$T/b" || exit 2
printf '{ println } :: import("std/fmt");\nmain :: (fn() -> unit)(println("hello"));\nexport(main);\n' > src/main.yo
printf '{ assert } :: import("std/assert");\ntest("sum", {\n  assert((i32(1) + i32(1)) == i32(2), "sum");\n});\n' > tests/sum.test.yo
printf '[package]\nname = "b"\nversion = "0.1.0"\n' > yo.toml
cat > build.yo <<'YO'
build :: import("std/build");
loud :: build.option(.{ name : "loud", description : "Not used" });
exe :: build.executable(.{ name : "b", root : "./src/main.yo" });
fast :: build.executable(.{ name : "fast", root : "./src/main.yo", optimize : .ReleaseSafe });
lib :: build.static_library(.{ name : "l", root : "./src/main.yo" });
install :: build.step("install", "all");
install.depend_on(exe);
install.depend_on(fast);
install.depend_on(lib);
programs :: build.step("programs", "What the LLVM backend builds");
programs.depend_on(exe);
programs.depend_on(fast);
YO
# The target the image is for, in the key that stands in its head.
HOST=$(head -c 4096 "$IMAGE" | tr '\0' '\n' | sed -n 's/^target //p' | head -n 1)
[ -n "$HOST" ] || bad "$IMAGE names no target"

# uses <times> <yo's arguments>: the command succeeds, and std came from the image each time it was asked for.
# <times> is the least number of evaluations that shows that the command did what the line is about.
uses() {
  least=$1; shift; n=$((n + 1))
  "$Y" "$@" --std-path "$STD" > "$T/log" 2>&1 < /dev/null || { bad "yo $*: it failed: $(grep -v '^image: used$' "$T/log" | tail -n 3)"; return; }
  not=$(grep '^image: ' "$T/log" | grep -vx 'image: used' | head -n 3)
  [ -z "$not" ] || { bad "yo $*: $not"; return; }
  [ "$(grep -cx 'image: used' "$T/log")" -ge "$least" ] || bad "yo $*: the image was asked for $(grep -cx 'image: used' "$T/log") times, expected $least"
}
# refuses <reason> <yo's arguments>: the image cannot serve this one. A line that stops to be true goes up.
refuses() {
  why=$1; shift; n=$((n + 1))
  "$Y" "$@" --std-path "$STD" > "$T/log" 2>&1 < /dev/null
  if ! grep -q '^image: ' "$T/log" || grep -qx 'image: used' "$T/log"; then bad "yo $*: the image was used, although \"$why\""; fi
}
c() { uses 1 compile src/main.yo --skip-c-compiler --emit-c-to out.c "$@"; }

c
c -g
c -s
c --optimize 2
c --optimize s
c --backend c
c --cc clang
c --cc gcc
c --sanitize address
c --sanitize thread
c --sanitize undefined
c --disable-sanitize
c --cflags '-g -Wall'
c -D N=1
c -I src -L src -l m
c --static
c --static-library
c --shared-library
c --target "$HOST"
c --line-directives
c --jobs 2
c --no-cache
c --verbose
c --profile
c --max-frame-size 65536
c --emit-deps out.d
uses 1 compile src/main.yo --skip-c-compiler --emit-c
uses 1 compile src/main.yo --skip-c-compiler --skip-codegen
uses 1 compile src/main.yo --skip-c-compiler --optimize 2 --emit-chunks auto -o out
uses 1 check src
uses 1 build --list-steps
uses 1 build --list-options
uses 1 build --dry-run -Dloud=true
refuses "a report of the proofs reads whole bodies, and an image holds packed ones" compile src/main.yo --skip-c-compiler --emit-c-to out.c --report
refuses "a report of the proofs reads whole bodies, and an image holds packed ones" check src --report
refuses "a watch evaluates a changed module again in the context that evaluation left, and an image has none" check src --watch-once
refuses "another target has other branches and sizes" compile src/main.yo --skip-c-compiler --emit-c-to out.c --target wasm32-wasip1

if command -v clang > /dev/null || command -v gcc > /dev/null; then
  uses 1 compile src/main.yo -g -o out
  t() { uses 1 test tests --parallel 1 "$@"; }
  t
  t --verbose
  t --optimize 2
  t --backend c
  t --disable-sanitize
  t --allocator debug
  t --together
  t --json
  # Once for the build file and once for each of the three artifacts.
  b() { uses 4 build "$@"; }
  b
  b --verbose
  b --summary
  b --backend c
  b --no-cache
  b --jobs 2
  b --target "$HOST"
  b -Dloud=true
  if command -v clang > /dev/null; then
    uses 1 compile src/main.yo --skip-c-compiler --cc clang --backend llvm --emit-llvm out.ll
    uses 1 compile src/main.yo --skip-c-compiler --cc clang --backend llvm -g --emit-llvm out.ll
    b --cc clang
    uses 3 build programs --backend llvm --cc clang
    t --backend llvm --cc clang
  fi
else
  echo "no C compiler: yo test, yo build and the LLVM backend are left out"
fi
[ $fail = 0 ] && echo "check-std-image-flags: ok ($n commands)"
exit $fail
