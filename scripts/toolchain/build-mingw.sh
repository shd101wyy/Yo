#!/bin/sh
# Builds the C library of the two Windows targets, x86_64- and aarch64-pc-windows-gnullvm: mingw-w64's headers, start
# files and import libraries over Windows' own UCRT (plans/backlog/BUNDLED_TOOLCHAIN.md §5.4). Nothing of Microsoft's is
# an input. scripts/toolchain/build-sysroots.sh is its caller, with that script's PATH: the compiler is `yo-cc`.
#
#   sh scripts/toolchain/build-mingw.sh <mingw-w64 source> <build dir> <sysroot dir>
#
# Writes <sysroot dir>/include, one set for both targets, and <sysroot dir>/<arch>-w64-mingw32/lib. clang looks for both
# there with `--target=<arch>-w64-mingw32 --sysroot=<sysroot dir>`.
#
# What is taken out for its licence, and what a new version is checked for: scripts/toolchain/mingw-w64-licences.
#
# MAP, JOBS: as in build-sysroots.sh.
set -eu
SRC=$1
BUILD=$2
OUT=$3

for arch in x86_64 aarch64; do
  target=$arch-w64-mingw32
  cc="clang --target=$target"
  mkdir -p "$BUILD/headers-$arch" "$BUILD/crt-$arch"
  # The CRT's configure asks for its headers where clang looks for them.
  root=$BUILD/root-$arch
  (
    cd "$BUILD/headers-$arch"
    "$SRC/mingw-w64-headers/configure" --host=$target --prefix="$root/$target" --with-default-msvcrt=ucrt \
      --with-default-win32-winnt=0x0A00 CC="$cc" >log 2>&1 && make install >>log 2>&1 || { tail -30 log; exit 1; }
  )
  case $arch in x86_64) libs="--disable-lib32 --enable-lib64" ;; *) libs="--disable-lib32 --disable-lib64 --enable-libarm64" ;; esac
  (
    cd "$BUILD/crt-$arch"
    # shellcheck disable=SC2086 # a list of options
    "$SRC/mingw-w64-crt/configure" --host=$target --prefix="$root/$target" --with-default-msvcrt=ucrt $libs \
      CC="$cc --sysroot=$root" CFLAGS="-O2 $MAP" AS="$cc" AR=llvm-ar RANLIB=llvm-ranlib DLLTOOL=llvm-dlltool >log 2>&1 &&
      make -j "$JOBS" >>log 2>&1 && make install >>log 2>&1 || { tail -30 log; exit 1; }
  )
  mkdir -p "$OUT/$target"
  cp -R "$root/$target/lib" "$OUT/$target/"
  # What `-pg` links, for gprof. It is Cygwin's, whose exception from the GPL is for open-source programs alone.
  # The build makes it for x86_64 alone.
  rm -f "$OUT/$target/lib/libgmon.a" "$OUT/$target"/lib/gcrt[0-2].o
done

diff -r "$BUILD/root-x86_64/x86_64-w64-mingw32/include" "$BUILD/root-aarch64/aarch64-w64-mingw32/include"
cp -R "$BUILD/root-x86_64/x86_64-w64-mingw32/include" "$OUT/"
# clang has its own, which it finds first. This one is GCC's, and its exception from the GPL is for programs that GCC compiles.
rm "$OUT/include/stdarg.h"
# Its licence is a file that mingw-w64 does not carry.
rm "$OUT/include/dxcapi.h"
if grep -rl 'GNU General Public License' "$OUT/include"; then
  echo "build-mingw.sh: the headers above are under the GPL" >&2
  exit 1
fi
