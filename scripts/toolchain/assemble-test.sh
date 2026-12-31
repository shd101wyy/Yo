#!/bin/sh
# assemble.py refuses a toolchain with a file of Apple's SDK, or with one whose origin and licence nobody wrote down.
#
#   sh scripts/toolchain/assemble-test.sh
set -eu
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
bad=0
# <what is expected in the error, or `ok`> <file> <its text>
check() {
  tree=$work/yo-toolchain-${host:-aarch64-apple-darwin}
  rm -rf "$tree"
  mkdir -p "$tree/bin" "$(dirname "$tree/$2")"
  case $tree in *windows*) echo x >"$tree/bin/yo-cc.exe" ;; *) echo x >"$tree/bin/yo-cc" ;; esac
  echo "$3" >"$tree/$2"
  if python3 -I scripts/toolchain/assemble.py --check "$tree" >"$work/log" 2>&1; then got=ok; else got=$(cat "$work/log"); fi
  case $got in
    *"$1"*) echo "ok: $2: $got" ;;
    *) echo "FAIL: $2: expected '$1', got '$got'"; bad=1 ;;
  esac
}
check ok NOTICES/a.txt x
check ok sysroot/x86_64-unknown-linux-gnu/include/stdio.h x
check ok sysroot/windows-gnullvm/include/windows.h x
check 'a .tbd file' sysroot/x86_64-unknown-linux-gnu/lib/libSystem.tbd x
check 'a path of an Apple SDK' sysroot/MacOSX.sdk/usr/include/a.h x
check 'a path of an Apple SDK' lib/clang/22/System/Library/Frameworks/a.h x
check 'a sysroot of a macOS target' sysroot/aarch64-apple-darwin/include/stdio.h x
check "a header under Apple's licence" lib/clang/22/include/a.h '/* @APPLE_OSREFERENCE_LICENSE_HEADER_START@ */'
check 'the path /Users/me/llvm/a.cpp inside' lib/clang/22/lib/darwin/libclang_rt.osx.a 'x /Users/me/llvm/a.cpp x'
check 'the path /home/me/llvm/a.cpp inside' runtime/aarch64-apple-darwin/mimalloc-lto.o 'x /home/me/llvm/a.cpp x'
check ok lib/clang/22/lib/darwin/libclang_rt.osx.a 'x /home/buildozer/aports/main/gcc/src/a.cc x'
check 'no origin for' bin/extra x
check 'no origin for' lib/libfoo.a x
check 'no origin for' share/a x
check 'no origin for' sysroot/riscv64-unknown-linux/include/a.h x
host=x86_64-pc-windows-gnullvm
check ok sysroot/windows-gnullvm/x86_64-w64-mingw32/lib/crt2.o x
check 'no origin for' bin/yo-cc x
# An archive in place of the tree it unpacks to: nothing was read, so nothing was checked.
echo x >"$work/yo-toolchain-aarch64-apple-darwin.tar.xz"
if python3 -I scripts/toolchain/assemble.py --check "$work/yo-toolchain-aarch64-apple-darwin.tar.xz" >"$work/log" 2>&1; then
  echo "FAIL: an archive passed"; bad=1
else
  grep -q 'no files' "$work/log" && echo "ok: an archive is refused" || { cat "$work/log"; bad=1; }
fi
exit $bad
