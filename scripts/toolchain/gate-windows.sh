#!/bin/sh
# G-T on Windows, the gate of the bundled toolchain (plans/backlog/BUNDLED_TOOLCHAIN.md §10): Yo and its toolchain on a
# machine with no Visual Studio and no other C compiler. gate.sh and gate-macos.sh are its Linux and macOS halves.
#
#   sh scripts/toolchain/gate-windows.sh <Yo bundle dir> <toolchain archive> <work dir> <part>
#
# <Yo bundle dir>      bin/yo.exe, std/, vendor/ and pack/, as a release lays them out
# <toolchain archive>  yo-toolchain-<id>-<arch>-pc-windows-gnullvm.tar.xz
# <part>               cc           yo-cc.exe alone: C, LLVM IR, ThinLTO, archives, debug information
#                      smoke        `yo compile`, `yo init`, `yo build`, every target
#                      self         `yo` compiled with the toolchain from the C in YO_C, and that `yo` checks ./std
#                      suite <I/N>  one part of the language suite and of std's tests
#
# Runs in Git's shell. It hides nothing itself and stops when it finds a compiler: `.github/workflows/toolchain.yml` moves
# Visual Studio, the Windows SDK, LLVM and MinGW away.
set -eu

BUNDLE=$(cd "$1" && pwd)
ARCHIVE=$(cd "$(dirname "$2")" && pwd)/$(basename "$2")
mkdir -p "$3"
WORK=$(cd "$3" && pwd)
part=$4
REPO=$PWD
fail() { echo "FAIL: $*"; exit 1; }
# A Windows program ends its lines with CR LF or with LF.
is() { [ "$(printf %s "$2" | tr -d '\r')" = "$3" ] || fail "$1 printed '$2', not '$3'"; echo "ok: $1"; }

for d in "/c/Program Files/Microsoft Visual Studio" "/c/Program Files (x86)/Microsoft Visual Studio" \
  "/c/Program Files (x86)/Windows Kits" "/c/Program Files/LLVM" /c/mingw64 /c/msys64 /c/Strawberry; do
  [ ! -e "$d" ] || fail "this machine has $d"
done
system=$(cygpath -u "$SYSTEMROOT")
o=$WORK/o-$(echo "$part-${5:-}" | tr -c 'a-z0-9\n' -)
rm -rf "$o"
mkdir -p "$o/home"
o=$(cygpath -m "$o")
export HOME="$o/home" USERPROFILE="$o/home" LOCALAPPDATA="$o/home/local" YO_MAIN_STACK_MB=4096 YO_CACHE_DIR="$o/home/cache"
PATH="$(cygpath -u "$o")/yo/bin:/usr/bin:/mingw64/bin:/clangarm64/bin:$system/System32:$system"
export PATH
for t in clang cc gcc cl link.exe zig ld lld-link; do
  # Git brings a `link` of its own, which makes hard links.
  case $(command -v $t || true) in '' | /usr/bin/link*) ;; *) fail "this machine has $(command -v $t)" ;; esac
done
case $(uname -s)-$(uname -m)-${PROCESSOR_ARCHITEW6432:-${PROCESSOR_ARCHITECTURE:-}} in *ARM64*) arch=aarch64 ;; *) arch=x86_64 ;; esac
own=$arch-pc-windows-gnullvm
llvm=$arch-w64-mingw32
echo "machine: $(uname -s), $own, $(nproc) processors"

cp -R "$BUNDLE" "$o/yo"
cp "$ARCHIVE" "$o/toolchain.tar.xz"
if yo toolchain install "$o/toolchain.tar.xz" >"$o/install.log" 2>&1; then
  echo "ok: yo toolchain install <file>"
elif grep -q 'no toolchain is published for\|is not the archive this yo takes' "$o/install.log"; then
  echo "fact: this yo does not pin the archive, so it is unpacked by hand"
  mkdir "$o/toolchain"
  "$system/System32/tar.exe" xf "$o/toolchain.tar.xz" -C "$o/toolchain" --strip-components=1
  for t in ld.lld ld64.lld lld-link llvm-symbolizer wasm-ld; do ln "$o/toolchain/bin/yo-cc.exe" "$o/toolchain/bin/$t.exe"; done
  export YO_TOOLCHAIN_DIR="$o/toolchain"
else
  cat "$o/install.log"
  fail "yo toolchain install <file>"
fi
T=$(yo toolchain path | tr -d '\r')
echo "toolchain: $T"
cd "$o"
cp "$REPO/scripts/toolchain/proof/hello.yo" "$REPO/scripts/toolchain/proof/hello-mimalloc.yo" .

case $part in
  cc)
    P=$(cygpath -m "$REPO")/scripts/toolchain/proof
    cc="$T/bin/yo-cc.exe clang --target=$llvm --sysroot=$T/sysroot/windows-gnullvm"
    WANT="yo-cc 42 3 1.414 22906492245"
    $cc -O2 -c "$P/hello.c" -o hello.o
    $cc -Wno-override-module -O2 -c "$P/add.ll" -o add.o
    $cc hello.o add.o -o two-steps.exe
    is "C and IR, compiled and linked in two steps" "$(./two-steps.exe)" "$WANT"
    $cc -Wno-override-module -O2 "$P/hello.c" "$P/add.ll" -o one-step.exe
    is "C and IR, one command" "$(./one-step.exe)" "$WANT"
    $cc -Wno-override-module -O2 -flto=thin "$P/hello.c" "$P/add.ll" -o lto.exe
    is "C and IR, ThinLTO" "$(./lto.exe)" "$WANT"
    "$T/bin/yo-cc.exe" llvm-ar rcs libadd.a add.o
    $cc hello.o libadd.a -o ar.exe
    is "an archive made by llvm-ar" "$(./ar.exe)" "$WANT"
    $cc -Wno-override-module -g -gcodeview -O1 "$P/hello.c" "$P/add.ll" -Wl,--pdb= -o debug.exe
    [ -s debug.pdb ] || fail "no debug.pdb"
    is "a program with debug information" "$(./debug.exe)" "$WANT"
    ;;
  smoke)
    s0=$(date +%s)
    yo compile hello.yo -v -o hello.exe >hello.log
    echo "time: hello.yo, -O0: $(($(date +%s) - s0)) s"
    is "yo compile" "$(./hello.exe)" "hello 2 16"
    grep -q -- "--target=$llvm " hello.log || { cat hello.log; fail "the default target is not $own"; }
    echo "ok: with no option it is the bundled toolchain and $own"
    yo compile hello.yo --cc bundled --target $own -o hello-named.exe >/dev/null
    is "yo compile, with both named" "$(./hello-named.exe)" "hello 2 16"
    yo compile hello-mimalloc.yo --optimize 2 -v -o hello-mi.exe >mi.log
    is "yo compile --optimize 2, with mimalloc" "$(./hello-mi.exe)" "hello 2 16"
    grep -q "runtime/$own/mimalloc.o" mi.log || { cat mi.log; fail "the toolchain's mimalloc was not linked"; }
    echo "ok: the toolchain's mimalloc is linked"
    yo compile hello.yo --optimize 2 --emit-chunks 2 -v -o hello-chunks.exe >chunks.log
    is "yo compile --emit-chunks 2, with ThinLTO" "$(./hello-chunks.exe)" "hello 2 16"
    yo compile hello.yo -g -o hello-g.exe >/dev/null
    is "yo compile -g" "$(./hello-g.exe)" "hello 2 16"
    [ -s hello-g.pdb ] || fail "no hello-g.pdb"
    echo "ok: its debug information is in hello-g.pdb"
    yo compile hello.yo --static-library -o libhello >/dev/null
    [ -s libhello.a ] || fail "no libhello.a"
    echo "ok: yo compile --static-library"

    mkdir project && cd project
    yo init demo >/dev/null 2>&1 || yo init >/dev/null
    cd "$(dirname "$(find . -name build.yo | head -1)")"
    yo build >"$o/build.log" 2>&1 || { cat "$o/build.log"; fail "yo build"; }
    exe=$(find yo-out -path '*/bin/*' -name '*.exe' | head -1)
    "$exe" >/dev/null || fail "the built program"
    echo "ok: yo init, yo build, and the program runs"
    cd "$o"

    for target in x86_64-unknown-linux-gnu aarch64-unknown-linux-gnu x86_64-unknown-linux-musl aarch64-unknown-linux-musl; do
      yo compile hello.yo --cc bundled --target $target -o "hello-$target" >/dev/null
      [ "$(head -c 4 "hello-$target" | tail -c 3)" = ELF ] || fail "the program for $target"
      echo "ok: a program for $target, not run"
    done
    for a in aarch64 x86_64; do
      yo compile hello.yo --cc bundled --target $a-pc-windows-gnullvm -o hello-$a.exe >/dev/null
      [ "$(head -c 2 hello-$a.exe)" = MZ ] || fail "the program for $a"
      echo "ok: a program for $a-pc-windows-gnullvm"
    done
    if yo compile hello.yo --cc bundled --target $arch-pc-windows-msvc -o no.exe >no.log 2>&1; then fail "a program for -msvc"; fi
    grep -q -- '-gnullvm' no.log || { cat no.log; fail "the error for -msvc"; }
    echo "ok: the error for -msvc"
    ls -l hello.exe hello-mi.exe
    ;;
  self)
    cp -R "$REPO/std" "$REPO/pack" "$REPO/vendor" "$REPO/spec-baseline.tsv" .
    s0=$(date +%s)
    "$T/bin/yo-cc.exe" clang --target=$llvm "--sysroot=$T/sysroot/windows-gnullvm" -std=c11 -fno-strict-aliasing -fwrapv \
      -ffp-contract=off -w -O2 "$(cygpath -m "${YO_C:?}")" -lws2_32 -lbcrypt -ladvapi32 -lsecur32 -lcrypt32 -o yo2.exe
    echo "time: the C of src/main.yo ($(wc -c <"$YO_C" | tr -d ' ') bytes), -O2: $(($(date +%s) - s0)) s"
    ./yo2.exe compile hello.yo --std-path ./std --cc bundled --target $own -o hello2.exe >/dev/null
    is "a program of the yo it built" "$(./hello2.exe)" "hello 2 16"
    ./yo2.exe check ./std --std-path ./std >check.log 2>&1 || { tail -50 check.log; fail "the yo it built does not check ./std"; }
    echo "ok: yo, built with the bundled toolchain, checks ./std"
    ;;
  suite)
    for f in tests src std vendor pack scripts yo.toml yo.lock spec-baseline.tsv toolchain.lock; do cp -R "$REPO/$f" .; done
    rc=0
    yo test ./tests --exclude tests/internal --exclude tests/cli-cases --std-path ./std --shard "$5" || rc=1
    yo test ./std --std-path ./std --shard "$5" || rc=1
    exit $rc
    ;;
  *) fail "no part $part" ;;
esac
