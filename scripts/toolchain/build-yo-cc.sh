#!/bin/sh
# Builds `yo-cc` for Linux x86_64: one static multicall executable with clang, lld and LLVM's archive tools
# (plans/backlog/BUNDLED_TOOLCHAIN.md §3). Runs INSIDE the Alpine image that toolchain.lock pins, as root, from the
# repository root. `.github/workflows/toolchain.yml` is its caller.
#
#   sh scripts/toolchain/build-yo-cc.sh <llvm source dir> <build dir> <output dir>
#
# Writes into <output dir>:
#   tree/bin/yo-cc              the executable, stripped, linked with mimalloc and scripts/musl-fastmem.c
#   tree/bin/ld.lld, …          symbolic links to it: clang looks for a linker by file name
#   tree/lib/clang/<major>/     clang's headers; compiler-rt's builtins and start objects for x86_64 musl
#   yo-cc-musl-malloc           the same objects linked with musl's own malloc and memcpy, to compare speed
#   yo-cc-more-tools            the same with llvm-symbolizer and dsymutil, to know what they would add
#   times.tsv                   seconds of each phase
#
# YO_CC_CONFIGURE_ONLY=1 stops after the configure step: a check of the options that takes a minute.
set -eu

SRC=$1
BUILD=$2
OUT=$3
JOBS=${JOBS:-$(nproc)}
TRIPLE=x86_64-unknown-linux-musl
TREE=$OUT/tree
mkdir -p "$BUILD" "$TREE/bin" "$OUT"

phase_start=$(date +%s)
phase() {
  now=$(date +%s)
  printf '%s\t%s\n' "$1" "$((now - phase_start))" | tee -a "$OUT/times.tsv"
  phase_start=$now
}

apk add --no-cache clang22 lld22 llvm22 cmake ninja-build python3 \
  musl-dev linux-headers libstdc++-dev gcc zlib-dev zlib-static zstd-dev zstd-static
export PATH="/usr/lib/ninja-build/bin:/usr/lib/llvm22/bin:$PATH"
clang --version
phase packages

# musl's malloc takes one lock for every thread and its x86_64 memcpy and memcmp are slow, so both are replaced, as in
# Yo's own static build (scripts/musl-compile.sh). Alpine's clang turns fortify on by default; that is undone too.
clang -std=c11 -O2 -fno-builtin -U_FORTIFY_SOURCE -c scripts/musl-fastmem.c -o "$BUILD/fastmem.o"
clang -std=c11 -O2 -fno-builtin -U_FORTIFY_SOURCE scripts/musl-fastmem-test.c "$BUILD/fastmem.o" -static \
  -o "$BUILD/fastmem-test"
"$BUILD/fastmem-test"
clang -std=c11 -O2 -U_FORTIFY_SOURCE -DMI_BUILD_RELEASE -DMI_MALLOC_OVERRIDE -DMI_LIBC_MUSL=1 -fno-builtin-malloc \
  -I vendor/mimalloc/include -c vendor/mimalloc/src/static.c -o "$BUILD/mimalloc.o"

# Only the tools the toolchain names go into the executable; LLVM's default multicall build holds 25.
OFF=""
for t in DEBUGINFOD DEBUGINFOD_FIND SYMBOLIZER RC CXXFILT OBJDUMP IFS NM READOBJ DWP CGDATA MT LIBTOOL_DARWIN LIPO \
  GSYMUTIL ML SIZE; do
  OFF="$OFF -DLLVM_TOOL_LLVM_${t}_BUILD=OFF"
done
OFF="$OFF -DLLVM_TOOL_DSYMUTIL_BUILD=OFF -DLLVM_TOOL_SANCOV_BUILD=OFF"
OFF="$OFF -DCLANG_TOOL_CLANG_SCAN_DEPS_BUILD=OFF -DCLANG_TOOL_CLANG_INSTALLAPI_BUILD=OFF"

# shellcheck disable=SC2086 # OFF is a list of options
cmake -G Ninja -S "$SRC/llvm" -B "$BUILD/llvm" \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_C_COMPILER=clang -DCMAKE_CXX_COMPILER=clang++ \
  -DCMAKE_C_FLAGS=-U_FORTIFY_SOURCE -DCMAKE_CXX_FLAGS=-U_FORTIFY_SOURCE \
  -DCMAKE_EXE_LINKER_FLAGS="-static $BUILD/mimalloc.o $BUILD/fastmem.o" \
  -DLLVM_ENABLE_LLD=ON \
  -DLLVM_ENABLE_PROJECTS="clang;lld" \
  -DLLVM_TARGETS_TO_BUILD="X86;AArch64;WebAssembly" \
  -DLLVM_TOOL_LLVM_DRIVER_BUILD=ON \
  -DLLVM_DEFAULT_TARGET_TRIPLE=$TRIPLE -DLLVM_HOST_TRIPLE=$TRIPLE \
  -DLLVM_ENABLE_ASSERTIONS=OFF -DLLVM_ENABLE_PIC=OFF -DLLVM_ENABLE_PLUGINS=OFF -DLLVM_ENABLE_BINDINGS=OFF \
  -DLLVM_ENABLE_LIBXML2=OFF -DLLVM_ENABLE_LIBEDIT=OFF -DLLVM_ENABLE_LIBPFM=OFF -DLLVM_ENABLE_CURL=OFF \
  -DLLVM_ENABLE_ZLIB=FORCE_ON -DZLIB_LIBRARY=/usr/lib/libz.a -DZLIB_INCLUDE_DIR=/usr/include \
  -DLLVM_ENABLE_ZSTD=FORCE_ON -DLLVM_USE_STATIC_ZSTD=ON \
  -DLLVM_INCLUDE_TESTS=OFF -DLLVM_INCLUDE_EXAMPLES=OFF -DLLVM_INCLUDE_BENCHMARKS=OFF -DLLVM_INCLUDE_DOCS=OFF \
  -DCLANG_ENABLE_STATIC_ANALYZER=OFF -DCLANG_PLUGIN_SUPPORT=OFF -DCLANG_INCLUDE_TESTS=OFF \
  -DCLANG_DEFAULT_LINKER=lld -DCLANG_DEFAULT_RTLIB=compiler-rt -DCLANG_DEFAULT_UNWINDLIB=none \
  -DCLANG_VENDOR=Yo \
  $OFF
sort "$BUILD/llvm/tools/llvm-driver/LLVMDriverTools.def"
phase configure
if [ "${YO_CC_CONFIGURE_ONLY:-}" = 1 ]; then exit 0; fi

ninja -C "$BUILD/llvm" -j "$JOBS" llvm-driver clang-resource-headers
phase "compile and link"

MAJOR=$(ls "$BUILD/llvm/lib/clang")
llvm-strip -o "$TREE/bin/yo-cc" "$BUILD/llvm/bin/llvm"
for name in ld.lld ld64.lld lld-link wasm-ld; do ln -s yo-cc "$TREE/bin/$name"; done
mkdir -p "$TREE/lib/clang/$MAJOR"
cp -R "$BUILD/llvm/lib/clang/$MAJOR/include" "$TREE/lib/clang/$MAJOR/"

# The same objects without the two replacements: the link command ninja used, less their names.
(
  cd "$BUILD/llvm"
  ninja -t commands llvm-driver | tail -1 |
    sed -e "s# $BUILD/mimalloc.o##g" -e "s# $BUILD/fastmem.o##g" -e 's# -o bin/llvm # -o bin/llvm-musl-malloc #' >"$BUILD/relink.sh"
  sh "$BUILD/relink.sh"
  llvm-strip -o "$OUT/yo-cc-musl-malloc" bin/llvm-musl-malloc
)
phase "second link"

# compiler-rt's builtins and start objects, compiled by yo-cc itself.
cmake -G Ninja -S "$SRC/compiler-rt/lib/builtins" -B "$BUILD/builtins" \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_C_COMPILER="$TREE/bin/yo-cc;clang" -DCMAKE_ASM_COMPILER="$TREE/bin/yo-cc;clang" \
  -DCMAKE_C_COMPILER_TARGET=$TRIPLE -DCMAKE_ASM_COMPILER_TARGET=$TRIPLE \
  -DCMAKE_AR=/usr/lib/llvm22/bin/llvm-ar -DCMAKE_RANLIB=/usr/lib/llvm22/bin/llvm-ranlib \
  -DCMAKE_TRY_COMPILE_TARGET_TYPE=STATIC_LIBRARY \
  -DCOMPILER_RT_DEFAULT_TARGET_ONLY=ON -DCOMPILER_RT_BUILD_CRT=ON \
  -DLLVM_ENABLE_PER_TARGET_RUNTIME_DIR=ON -DCOMPILER_RT_INSTALL_PATH="$TREE/lib/clang/$MAJOR"
ninja -C "$BUILD/builtins" -j "$JOBS" install
phase "builtins"

# What two more tools would add: a symbolizer for the stack traces of a sanitizer, and dsymutil for macOS debug builds.
# A measurement: when it fails, the toolchain above is still whole.
if cmake -S "$SRC/llvm" -B "$BUILD/llvm" -DLLVM_TOOL_LLVM_SYMBOLIZER_BUILD=ON -DLLVM_TOOL_DSYMUTIL_BUILD=ON >/dev/null &&
  ninja -C "$BUILD/llvm" -j "$JOBS" llvm-driver &&
  llvm-strip -o "$OUT/yo-cc-more-tools" "$BUILD/llvm/bin/llvm"; then
  phase "two more tools"
else
  echo "::warning::the size with two more tools was not measured"
fi
find "$TREE" \( -name '*.a' -o -name 'clang_rt*' \) -exec ls -l {} +
