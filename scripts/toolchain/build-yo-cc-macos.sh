#!/bin/sh
# Builds `yo-cc` for a macOS host: one multicall executable with clang, lld, LLVM's archive tools, llvm-symbolizer and
# dsymutil (plans/backlog/BUNDLED_TOOLCHAIN.md §3 and §5.5). Runs on macOS with Apple's Command Line Tools or Xcode, from
# the repository root. A Mac of either architecture builds it for both. `.github/workflows/toolchain.yml` is its caller.
#
#   sh scripts/toolchain/build-yo-cc-macos.sh <arm64|x86_64> <sources dir> <build dir> <output dir>
#
# <sources dir>: what `fetch-pins.sh <dir> llvm zlib zstd cmake-macos ninja-macos` leaves there.
# Writes into <output dir>, as build-yo-cc.sh does: tree/ and times.tsv. No file of Apple's SDK is in it.
#
# YO_CC_CONFIGURE_ONLY=1 stops after the configure step. Started again with the same <build dir>, it goes on where it was.
set -eu

ARCH=$1
SRC=$(cd "$2" && pwd)
mkdir -p "$3" "$4"
BUILD=$(cd "$3" && pwd)
OUT=$(cd "$4" && pwd)
JOBS=${JOBS:-$(sysctl -n hw.ncpu)}
TREE=$OUT/tree
export PATH="$SRC/cmake-macos/CMake.app/Contents/bin:$SRC/ninja-macos:/usr/bin:/bin:/usr/sbin:/sbin"
MACOSX_DEPLOYMENT_TARGET=$(awk '$1 == "macos-target" { print $2 }' toolchain.lock)
export MACOSX_DEPLOYMENT_TARGET
# No path of this machine in an object, whatever flags a build passes on: clang adds these to every command.
export CCC_OVERRIDE_OPTIONS="# +-ffile-prefix-map=$SRC=src +-ffile-prefix-map=$BUILD=build"

phase_start=$(date +%s)
phase() {
  now=$(date +%s)
  printf '%s\t%s\n' "$1" "$((now - phase_start))" | tee -a "$OUT/times.tsv"
  phase_start=$now
}
clang --version
echo "SDK: $(xcrun --show-sdk-version)"

HOST="-DCMAKE_OSX_ARCHITECTURES=$ARCH -DCMAKE_OSX_DEPLOYMENT_TARGET=$MACOSX_DEPLOYMENT_TARGET"
# For the other architecture cmake has to know that it cannot run what it builds: LLVM then builds its generators twice.
if [ "$ARCH" != "$(uname -m)" ]; then
  HOST="$HOST -DCMAKE_SYSTEM_NAME=Darwin -DCMAKE_SYSTEM_PROCESSOR=$ARCH"
fi

# zlib and zstd, as static libraries: the system has no zstd, and its zlib is not one we pin.
LIBS=$BUILD/libs
mkdir -p "$LIBS/include" "$BUILD/zlib" "$BUILD/zstd"
if [ ! -e "$LIBS/libz.a" ]; then
  (cd "$BUILD/zlib" && clang -arch "$ARCH" -O2 -w -DHAVE_UNISTD_H -c "$SRC"/zlib/*.c)
  libtool -static -o "$LIBS/libz.a" "$BUILD"/zlib/*.o
  cp "$SRC/zlib/zlib.h" "$SRC/zlib/zconf.h" "$LIBS/include/"
fi
if [ ! -e "$LIBS/libzstd.a" ]; then
  # The assembler version of the decoder is x86_64's alone, and is left out for one source on both.
  (cd "$BUILD/zstd" && clang -arch "$ARCH" -O2 -w -DZSTD_DISABLE_ASM -DZSTD_MULTITHREAD -c \
    "$SRC"/zstd/lib/common/*.c "$SRC"/zstd/lib/compress/*.c "$SRC"/zstd/lib/decompress/*.c)
  libtool -static -o "$LIBS/libzstd.a" "$BUILD"/zstd/*.o
  cp "$SRC/zstd/lib/zstd.h" "$SRC/zstd/lib/zstd_errors.h" "$LIBS/include/"
fi

# LLVM's libc++ from the same source, static. The system's own depends on the version of macOS, and what an old one does
# not have the SDK's headers refuse to compile.
CXX=$BUILD/libcxx
if [ ! -e "$CXX/lib/libc++.a" ]; then
  # shellcheck disable=SC2086 # a list of options
  cmake -G Ninja -S "$SRC/llvm/runtimes" -B "$BUILD/libcxx-build" $HOST --log-level=WARNING \
    -DCMAKE_BUILD_TYPE=Release -DCMAKE_C_COMPILER=clang -DCMAKE_CXX_COMPILER=clang++ \
    "-DLLVM_ENABLE_RUNTIMES=libcxx;libcxxabi" -DLLVM_INCLUDE_TESTS=OFF \
    -DLIBCXX_ENABLE_SHARED=OFF -DLIBCXXABI_ENABLE_SHARED=OFF -DLIBCXX_INCLUDE_TESTS=OFF -DLIBCXXABI_INCLUDE_TESTS=OFF \
    -DLIBCXX_INCLUDE_BENCHMARKS=OFF -DLIBCXXABI_USE_LLVM_UNWINDER=OFF \
    -DCMAKE_INSTALL_PREFIX="$CXX"
  ninja -C "$BUILD/libcxx-build" -j "$JOBS" install-cxx install-cxxabi >"$BUILD/libcxx.log" || { tail -50 "$BUILD/libcxx.log"; exit 1; }
fi
# compiler-rt's builtins from the same source, before the ones that Apple's clang adds to every link: the first library
# that has a name gives it.
RT=$BUILD/rt/lib/darwin/libclang_rt.osx.a
if [ ! -e "$RT" ]; then
  # shellcheck disable=SC2086 # a list of options
  cmake -G Ninja -S "$SRC/llvm/compiler-rt/lib/builtins" -B "$BUILD/rt-build" $HOST --log-level=WARNING \
    -DCMAKE_BUILD_TYPE=Release -DCMAKE_C_COMPILER=clang -DCMAKE_CXX_COMPILER=clang++ -DCMAKE_ASM_COMPILER=clang \
    -DLLVM_CMAKE_DIR="$SRC/llvm/llvm/cmake/modules" -DCOMPILER_RT_INSTALL_PATH="$BUILD/rt" \
    -DCMAKE_TRY_COMPILE_TARGET_TYPE=STATIC_LIBRARY "-DDARWIN_osx_BUILTIN_ARCHS=$ARCH" \
    -DCOMPILER_RT_ENABLE_IOS=OFF -DCOMPILER_RT_ENABLE_WATCHOS=OFF -DCOMPILER_RT_ENABLE_TVOS=OFF \
    -DCOMPILER_RT_ENABLE_XROS=OFF -DCOMPILER_RT_ENABLE_MACCATALYST=OFF
  ninja -C "$BUILD/rt-build" -j "$JOBS" install >"$BUILD/rt.log" || { tail -50 "$BUILD/rt.log"; exit 1; }
fi
phase "zlib, zstd, libc++ and compiler-rt's builtins"

. scripts/toolchain/yo-cc-options.sh
# shellcheck disable=SC2086 # lists of options
cmake -G Ninja -S "$SRC/llvm/llvm" -B "$BUILD/llvm" $OPTIONS $HOST \
  -DCMAKE_C_COMPILER=clang -DCMAKE_CXX_COMPILER=clang++ \
  -DCMAKE_CXX_FLAGS="-nostdinc++ -isystem $CXX/include/c++/v1" \
  -DCMAKE_EXE_LINKER_FLAGS="-nostdlib++ $CXX/lib/libc++.a $CXX/lib/libc++abi.a $RT -Wl,-map,$BUILD/link.map" \
  -DLLVM_DEFAULT_TARGET_TRIPLE="$ARCH-apple-darwin" -DLLVM_HOST_TRIPLE="$ARCH-apple-darwin" \
  -DLLVM_ENABLE_EXPORTED_SYMBOLS_IN_EXECUTABLES=OFF \
  -DZLIB_LIBRARY="$LIBS/libz.a" -DZLIB_INCLUDE_DIR="$LIBS/include" \
  -Dzstd_LIBRARY="$LIBS/libzstd.a" -Dzstd_STATIC_LIBRARY="$LIBS/libzstd.a" -Dzstd_INCLUDE_DIR="$LIBS/include" \
  -DLLVM_TOOL_DSYMUTIL_BUILD=ON
sort "$BUILD/llvm/tools/llvm-driver/LLVMDriverTools.def"
phase configure
if [ "${YO_CC_CONFIGURE_ONLY:-}" = 1 ]; then exit 0; fi

ninja -C "$BUILD/llvm" -j "$JOBS" llvm-driver clang-resource-headers
phase "compile and link"

MAJOR=$(ls "$BUILD/llvm/lib/clang")
rm -rf "$TREE"
mkdir -p "$TREE/bin" "$TREE/lib/clang/$MAJOR"
strip -o "$TREE/bin/yo-cc" "$BUILD/llvm/bin/llvm"
# An arm64 Mac runs no program without a signature. This one names nobody (§5.5).
codesign --force --sign - --identifier yo-cc "$TREE/bin/yo-cc"
# clang looks for its linker and for dsymutil by file name, and a sanitizer for llvm-symbolizer.
for name in ld.lld ld64.lld lld-link wasm-ld llvm-symbolizer dsymutil; do ln -s yo-cc "$TREE/bin/$name"; done
cp -R "$BUILD/llvm/lib/clang/$MAJOR/include" "$TREE/lib/clang/$MAJOR/"

# Every library that was linked in, by the linker's own map. One that is not from this build is Apple's, and no part of ours.
# The symbols further down in the map are not all UTF-8, which stops a `sed` that reads them as text.
LC_ALL=C sed -n -e '/^# Sections:/q' -e 's/^\[ *[0-9]*\] \(.*\.a\)[(\[].*/\1/p' "$BUILD/link.map" | sort | uniq -c | sort -rn >"$OUT/linked.txt"
if [ ! -s "$OUT/linked.txt" ]; then echo "build-yo-cc-macos.sh: the linker's map names no library" >&2; exit 1; fi
if grep -v " $BUILD/" "$OUT/linked.txt" | grep -v ' lib/'; then
  echo "build-yo-cc-macos.sh: the libraries above are linked into yo-cc and are not from the pinned sources" >&2
  exit 1
fi

# Only what every macOS has may be loaded.
otool -L "$TREE/bin/yo-cc"
if otool -L "$TREE/bin/yo-cc" | tail -n +2 | grep -v -e ' */usr/lib/libSystem\.B\.dylib ' \
  -e '/System/Library/Frameworks/CoreFoundation\.framework/'; then
  echo "build-yo-cc-macos.sh: yo-cc loads the libraries above, which are not the system's own two" >&2
  exit 1
fi
