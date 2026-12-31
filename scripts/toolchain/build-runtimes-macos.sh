#!/bin/sh
# Builds the compiler's runtimes and mimalloc for both macOS targets (plans/backlog/BUNDLED_TOOLCHAIN.md §5.5, §6 and
# §9), with the `yo-cc` of this Mac against the SDK of this Mac. No file of the SDK is in the result.
# `.github/workflows/toolchain.yml` is its caller.
#
#   sh scripts/toolchain/build-runtimes-macos.sh <yo-cc tree> <sources dir> <build dir> <output dir>
#
# <yo-cc tree>    tree/ of scripts/toolchain/build-yo-cc-macos.sh, for this Mac's architecture
# <sources dir>   what `fetch-pins.sh <dir> llvm cmake-macos ninja-macos` leaves there
#
# Writes into <output dir>, laid out as build-sysroots.sh does:
#   common/lib/clang/<major>/lib/darwin/              compiler-rt's builtins, both architectures in one file
#   common/runtime/<target>/                          mimalloc
#   sanitizers/<target>/lib/clang/<major>/lib/darwin/ ASan, TSan and UBSan, for the hosts of that architecture alone
set -eu

TREE=$(cd "$1" && pwd)
SRC=$(cd "$2" && pwd)
mkdir -p "$3" "$4"
BUILD=$(cd "$3" && pwd)
OUT=$(cd "$4" && pwd)
JOBS=${JOBS:-$(sysctl -n hw.ncpu)}
MIMALLOC=$PWD/vendor/mimalloc
export PATH="$SRC/cmake-macos/CMake.app/Contents/bin:$SRC/ninja-macos:/usr/bin:/bin:/usr/sbin:/sbin"
MACOSX_DEPLOYMENT_TARGET=$(awk '$1 == "macos-target" { print $2 }' toolchain.lock)
SDKROOT=$(xcrun --show-sdk-path)
export MACOSX_DEPLOYMENT_TARGET SDKROOT
MAJOR=$(ls "$TREE/lib/clang")
mkdir -p "$BUILD/bin"
for name in clang clang++; do ln -sf "$TREE/bin/yo-cc" "$BUILD/bin/$name"; done
# No path of this machine in an object. clang adds these to every command: the build of the builtins passes no flags on.
export CCC_OVERRIDE_OPTIONS="# +-ffile-prefix-map=$SRC=src +-ffile-prefix-map=$BUILD=build +-ffile-prefix-map=$SDKROOT=sdk"

# compiler-rt's cmake: <source dir> <build dir> <install dir> <options>
runtimes() {
  src=$1 dir=$2 to=$3
  shift 3
  cmake -G Ninja -S "$src" -B "$dir" --log-level=WARNING \
    -DCMAKE_BUILD_TYPE=Release -DCMAKE_OSX_DEPLOYMENT_TARGET="$MACOSX_DEPLOYMENT_TARGET" \
    -DCMAKE_C_COMPILER="$BUILD/bin/clang" -DCMAKE_CXX_COMPILER="$BUILD/bin/clang++" -DCMAKE_ASM_COMPILER="$BUILD/bin/clang" \
    -DCMAKE_SHARED_LINKER_FLAGS="-Wl,-oso_prefix,$BUILD/" \
    -DLLVM_CMAKE_DIR="$SRC/llvm/llvm/cmake/modules" -DCOMPILER_RT_INSTALL_PATH="$to" \
    -DCOMPILER_RT_ENABLE_IOS=OFF -DCOMPILER_RT_ENABLE_WATCHOS=OFF -DCOMPILER_RT_ENABLE_TVOS=OFF \
    -DCOMPILER_RT_ENABLE_XROS=OFF -DCOMPILER_RT_ENABLE_MACCATALYST=OFF "$@"
  ninja -C "$dir" -j "$JOBS" install >"$dir.log" || { tail -50 "$dir.log"; exit 1; }
}

runtimes "$SRC/llvm/compiler-rt/lib/builtins" "$BUILD/builtins" "$BUILD/builtins-out" \
  -DCMAKE_TRY_COMPILE_TARGET_TYPE=STATIC_LIBRARY "-DDARWIN_osx_BUILTIN_ARCHS=arm64;x86_64"
rm -rf "$OUT/common" "$OUT/sanitizers"
lib=$OUT/common/lib/clang/$MAJOR/lib/darwin
mkdir -p "$lib"
cp "$BUILD/builtins-out/lib/darwin/libclang_rt.osx.a" "$lib/"
lipo -info "$lib/libclang_rt.osx.a"
# The sanitizers below are linked with them.
mkdir -p "$TREE/lib/clang/$MAJOR/lib/darwin"
cp "$lib/libclang_rt.osx.a" "$TREE/lib/clang/$MAJOR/lib/darwin/"

for arch in arm64 x86_64; do
  case $arch in arm64) target=aarch64-apple-darwin ;; *) target=$arch-apple-darwin ;; esac

  # mimalloc, with the flags `yo compile --optimize 2` gives it (src/cli.yo), and a bitcode twin for ThinLTO.
  dir=$OUT/common/runtime/$target
  mkdir -p "$dir"
  for lto in "" thin; do
    # Bitcode keeps the name of its source as it was given: a relative one.
    (cd "$MIMALLOC" && "$BUILD/bin/clang" --target=$target "-isysroot$SDKROOT" -std=c11 -fno-strict-aliasing -fwrapv \
      -ffp-contract=off -w -O2 ${lto:+-flto=$lto} -Iinclude -DMI_BUILD_RELEASE -c src/static.c -o "$dir/mimalloc${lto:+-lto}.o")
  done

  runtimes "$SRC/llvm/compiler-rt" "$BUILD/san-$arch" "$BUILD/san-$arch-out" "-DDARWIN_osx_ARCHS=$arch" \
    -DCOMPILER_RT_BUILD_BUILTINS=OFF -DCOMPILER_RT_BUILD_LIBFUZZER=OFF -DCOMPILER_RT_BUILD_PROFILE=OFF \
    -DCOMPILER_RT_BUILD_CTX_PROFILE=OFF -DCOMPILER_RT_BUILD_MEMPROF=OFF -DCOMPILER_RT_BUILD_ORC=OFF \
    -DCOMPILER_RT_BUILD_XRAY=OFF -DCOMPILER_RT_BUILD_GWP_ASAN=OFF -DCOMPILER_RT_INCLUDE_TESTS=OFF \
    "-DCOMPILER_RT_SANITIZERS_TO_BUILD=asan;tsan"
  lib=$OUT/sanitizers/$target/lib/clang/$MAJOR/lib/darwin
  mkdir -p "$lib"
  for s in asan tsan ubsan; do
    cp "$BUILD/san-$arch-out/lib/darwin/libclang_rt.${s}_osx_dynamic.dylib" "$lib/"
    otool -L "$lib/libclang_rt.${s}_osx_dynamic.dylib"
    codesign --verify "$lib/libclang_rt.${s}_osx_dynamic.dylib"
  done
  mkdir -p "$OUT/sanitizers/$target/lib/clang/$MAJOR/share"
  cp "$BUILD/san-$arch-out/share/asan_ignorelist.txt" "$OUT/sanitizers/$target/lib/clang/$MAJOR/share/"
done
(cd "$MIMALLOC" && find include src -type f | LC_ALL=C sort | xargs cat | shasum -a 256 | cut -d' ' -f1) \
  >"$OUT/mimalloc.sha256"
du -sh "$OUT"/common/* "$OUT"/sanitizers/*
