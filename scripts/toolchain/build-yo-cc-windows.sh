#!/bin/sh
# Builds `yo-cc.exe` for a Windows host on Linux: the published `yo-cc` compiles LLVM's sources against mingw-w64 and
# LLVM's own libc++ (plans/backlog/BUNDLED_TOOLCHAIN.md §10.1, W1). Runs INSIDE the Alpine image that toolchain.lock pins,
# as root, from the repository root. Alpine's clang makes the generators that the build runs itself. Nothing of
# Microsoft's is an input. `.github/workflows/toolchain.yml` is its caller.
#
#   sh scripts/toolchain/build-yo-cc-windows.sh <x86_64|aarch64> <toolchain dir> <sources dir> <build dir> <output dir>
#
# <toolchain dir>  an unpacked archive of the toolchain for this machine
# <sources dir>    what `fetch-pins.sh <dir> llvm mingw-w64 zlib zstd` leaves there
#
# Writes into <output dir>, as build-yo-cc.sh does: tree/ and times.tsv. The tree has no links: Windows makes a link for an
# administrator alone, so `yo` makes them after unpacking (§10.1, W3).
#
# YO_CC_CONFIGURE_ONLY=1 stops after the configure step. Started again with the same <build dir>, it goes on where it was.
set -eu
ARCH=$1
TOOLS=$2
SRC=$3
BUILD=$4
OUT=$5
JOBS=${JOBS:-$(nproc)}
TARGET=$ARCH-w64-mingw32
TREE=$OUT/tree
mkdir -p "$BUILD/bin" "$OUT"

phase_start=$(date +%s)
phase() {
  now=$(date +%s)
  printf '%s\t%s\n' "$1" "$((now - phase_start))" | tee -a "$OUT/times.tsv"
  phase_start=$now
}

# Tools, and what LLVM's generators are built with, which run here alone: no file of a package goes into the output, so Alpine's
# current ones do. What they were is in the log.
apk add --no-cache -q clang22 lld22 llvm22 cmake ninja-build python3 musl-dev linux-headers libstdc++-dev gcc make patch
apk info -v | LC_ALL=C sort
export PATH="/usr/lib/ninja-build/bin:/usr/lib/llvm22/bin:$PATH"
if [ ! -e "$BUILD/tc" ]; then cp -a "$TOOLS" "$BUILD/tc"; fi
for name in clang clang++ llvm-ar llvm-ranlib llvm-dlltool; do ln -sf "$BUILD/tc/bin/yo-cc" "$BUILD/bin/$name"; done
MAJOR=$(ls "$BUILD/tc/lib/clang")
ROOT=$BUILD/root
MAP="-ffile-prefix-map=$SRC=src -ffile-prefix-map=$BUILD=build"

# What every cmake below is told of the target.
CROSS="-DCMAKE_BUILD_TYPE=Release -DCMAKE_SYSTEM_NAME=Windows -DCMAKE_SYSTEM_PROCESSOR=$ARCH
  -DCMAKE_C_COMPILER=$BUILD/bin/clang -DCMAKE_CXX_COMPILER=$BUILD/bin/clang++ -DCMAKE_ASM_COMPILER=$BUILD/bin/clang
  -DCMAKE_C_COMPILER_TARGET=$TARGET -DCMAKE_CXX_COMPILER_TARGET=$TARGET -DCMAKE_ASM_COMPILER_TARGET=$TARGET
  -DCMAKE_AR=$BUILD/bin/llvm-ar -DCMAKE_RANLIB=$BUILD/bin/llvm-ranlib -DCMAKE_SYSROOT=$ROOT
  -DCMAKE_FIND_ROOT_PATH_MODE_PROGRAM=NEVER -DCMAKE_FIND_ROOT_PATH_MODE_LIBRARY=ONLY -DCMAKE_FIND_ROOT_PATH_MODE_INCLUDE=ONLY"

if [ ! -e "$ROOT/include/windows.h" ]; then
  (export PATH="$BUILD/bin:$PATH"; MAP="$MAP" JOBS=$JOBS sh scripts/toolchain/build-mingw.sh "$SRC/mingw-w64" "$BUILD/mingw" "$ROOT")
fi
if [ ! -e "$BUILD/rt-done" ]; then
  # shellcheck disable=SC2086 # a list of options
  cmake -G Ninja -S "$SRC/llvm/compiler-rt/lib/builtins" -B "$BUILD/rt" --log-level=WARNING $CROSS \
    -DCMAKE_TRY_COMPILE_TARGET_TYPE=STATIC_LIBRARY -DLLVM_CMAKE_DIR="$SRC/llvm/llvm/cmake/modules" \
    -DCOMPILER_RT_DEFAULT_TARGET_ONLY=ON -DLLVM_ENABLE_PER_TARGET_RUNTIME_DIR=ON \
    -DCOMPILER_RT_INSTALL_PATH="$BUILD/tc/lib/clang/$MAJOR"
  ninja -C "$BUILD/rt" -j "$JOBS" install >"$BUILD/rt.log" || { tail -50 "$BUILD/rt.log"; exit 1; }
  touch "$BUILD/rt-done"
fi
phase "mingw-w64 and compiler-rt's builtins"

LIBS=$BUILD/libs
mkdir -p "$LIBS/include" "$BUILD/zlib" "$BUILD/zstd"
CC="$BUILD/bin/clang --target=$TARGET --sysroot=$ROOT -O2 -w $MAP"
if [ ! -e "$LIBS/libz.a" ]; then
  (cd "$BUILD/zlib" && $CC -c "$SRC"/zlib/*.c)
  "$BUILD/bin/llvm-ar" rcs "$LIBS/libz.a" "$BUILD"/zlib/*.o
  cp "$SRC/zlib/zlib.h" "$SRC/zlib/zconf.h" "$LIBS/include/"
fi
if [ ! -e "$LIBS/libzstd.a" ]; then
  (cd "$BUILD/zstd" && $CC -DZSTD_DISABLE_ASM -DZSTD_MULTITHREAD -c \
    "$SRC"/zstd/lib/common/*.c "$SRC"/zstd/lib/compress/*.c "$SRC"/zstd/lib/decompress/*.c)
  "$BUILD/bin/llvm-ar" rcs "$LIBS/libzstd.a" "$BUILD"/zstd/*.o
  cp "$SRC/zstd/lib/zstd.h" "$SRC/zstd/lib/zstd_errors.h" "$LIBS/include/"
fi

# LLVM's libc++, libc++abi and libunwind, static, over Windows' own threads.
CXX=$BUILD/libcxx
if [ ! -e "$CXX/lib/libc++.a" ]; then
  # shellcheck disable=SC2086 # a list of options
  cmake -G Ninja -S "$SRC/llvm/runtimes" -B "$BUILD/libcxx-build" $CROSS --log-level=WARNING \
    -DCMAKE_C_FLAGS="$MAP" -DCMAKE_CXX_FLAGS="$MAP" -DCMAKE_ASM_FLAGS="$MAP" \
    -DCMAKE_C_COMPILER_WORKS=TRUE -DCMAKE_CXX_COMPILER_WORKS=TRUE \
    "-DLLVM_ENABLE_RUNTIMES=libunwind;libcxxabi;libcxx" -DLLVM_INCLUDE_TESTS=OFF \
    -DLIBUNWIND_USE_COMPILER_RT=ON -DLIBUNWIND_ENABLE_SHARED=OFF -DLIBUNWIND_INCLUDE_TESTS=OFF \
    -DLIBCXXABI_USE_COMPILER_RT=ON -DLIBCXXABI_USE_LLVM_UNWINDER=ON -DLIBCXXABI_ENABLE_SHARED=OFF -DLIBCXXABI_INCLUDE_TESTS=OFF \
    -DLIBCXX_USE_COMPILER_RT=ON -DLIBCXX_ENABLE_SHARED=OFF -DLIBCXX_ENABLE_STATIC_ABI_LIBRARY=ON -DLIBCXX_CXX_ABI=libcxxabi \
    -DLIBCXX_HAS_WIN32_THREAD_API=ON -DLIBCXXABI_HAS_WIN32_THREAD_API=ON -DLIBCXX_INCLUDE_TESTS=OFF -DLIBCXX_INCLUDE_BENCHMARKS=OFF \
    -DCMAKE_INSTALL_PREFIX="$CXX"
  ninja -C "$BUILD/libcxx-build" -j "$JOBS" install-unwind install-cxxabi install-cxx >"$BUILD/libcxx.log" || { tail -50 "$BUILD/libcxx.log"; exit 1; }
fi
phase "zlib, zstd, libc++"

. scripts/toolchain/yo-cc-options.sh
# The generators run here, so LLVM builds them a second time with Alpine's compiler.
# shellcheck disable=SC2086 # lists of options
cmake -G Ninja -S "$SRC/llvm/llvm" -B "$BUILD/llvm" $OPTIONS $CROSS \
  -DCMAKE_RC_COMPILER=/usr/lib/llvm22/bin/llvm-windres \
  "-DCROSS_TOOLCHAIN_FLAGS_NATIVE=-DCMAKE_C_COMPILER=/usr/lib/llvm22/bin/clang;-DCMAKE_CXX_COMPILER=/usr/lib/llvm22/bin/clang++" \
  -DCMAKE_C_FLAGS="$MAP" -DCMAKE_CXX_FLAGS="$MAP -nostdinc++ -isystem $CXX/include/c++/v1 -D_LIBCPP_DISABLE_VISIBILITY_ANNOTATIONS -D_LIBCXXABI_DISABLE_VISIBILITY_ANNOTATIONS" \
  -DCMAKE_EXE_LINKER_FLAGS="-static -nostdlib++ -unwindlib=none -L$CXX/lib -Wl,-Map,$BUILD/link.map" \
  -DCMAKE_CXX_STANDARD_LIBRARIES="$CXX/lib/libc++.a $CXX/lib/libunwind.a" \
  -DLLVM_DEFAULT_TARGET_TRIPLE=$TARGET -DLLVM_HOST_TRIPLE=$TARGET \
  -DZLIB_LIBRARY="$LIBS/libz.a" -DZLIB_INCLUDE_DIR="$LIBS/include" \
  -Dzstd_LIBRARY="$LIBS/libzstd.a" -Dzstd_STATIC_LIBRARY="$LIBS/libzstd.a" -Dzstd_INCLUDE_DIR="$LIBS/include" \
  -DLLVM_TOOL_DSYMUTIL_BUILD=OFF
sort "$BUILD/llvm/tools/llvm-driver/LLVMDriverTools.def"
phase configure
if [ "${YO_CC_CONFIGURE_ONLY:-}" = 1 ]; then exit 0; fi

ninja -C "$BUILD/llvm" -j "$JOBS" llvm-driver clang-resource-headers
phase "compile and link"

rm -rf "$TREE"
mkdir -p "$TREE/bin" "$TREE/lib/clang/$MAJOR"
llvm-strip -o "$TREE/bin/yo-cc.exe" "$BUILD/llvm/bin/llvm.exe"
cp -R "$BUILD/llvm/lib/clang/$MAJOR/include" "$TREE/lib/clang/$MAJOR/"

# Only what every Windows since 10 has may be loaded.
llvm-readobj --coff-imports "$TREE/bin/yo-cc.exe" | sed -n 's/^  Name: //p' | tr 'A-Z' 'a-z' | sort -u | tee "$OUT/imports.txt"
if grep -v -E '^(api-ms-win-crt-[a-z0-9-]+|kernel32|advapi32|ole32|oleaut32|shell32|user32|ntdll|ws2_32|psapi|version|bcrypt)\.dll$' "$OUT/imports.txt"; then
  echo "build-yo-cc-windows.sh: yo-cc.exe loads the libraries above, which are not Windows' own" >&2
  exit 1
fi
