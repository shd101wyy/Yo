#!/bin/sh
# Builds `yo-cc` for this machine's Linux architecture: one static multicall executable with clang, lld, LLVM's archive
# tools and llvm-symbolizer (plans/backlog/BUNDLED_TOOLCHAIN.md §3). Runs INSIDE the Alpine image that toolchain.lock
# pins, as root, from the repository root. `.github/workflows/toolchain.yml` is its caller.
#
#   sh scripts/toolchain/build-yo-cc.sh <llvm source dir> <build dir> <output dir>
#
# Writes into <output dir>:
#   tree/bin/yo-cc              the executable, stripped, linked with mimalloc and scripts/musl-fastmem.c
#   tree/bin/ld.lld, …          symbolic links to it: clang looks for a linker, and a sanitizer for llvm-symbolizer, by
#                               file name
#   tree/lib/clang/<major>/     clang's headers; the libraries come from scripts/toolchain/build-sysroots.sh
#   times.tsv                   seconds of each phase
#
# YO_CC_CONFIGURE_ONLY=1 stops after the configure step: a check of the options that takes a minute.
set -eu

SRC=$1
BUILD=$2
OUT=$3
JOBS=${JOBS:-$(nproc)}
TRIPLE=$(uname -m)-unknown-linux-musl
TREE=$OUT/tree
mkdir -p "$BUILD" "$TREE/bin" "$OUT"

phase_start=$(date +%s)
phase() {
  now=$(date +%s)
  printf '%s\t%s\n' "$1" "$((now - phase_start))" | tee -a "$OUT/times.tsv"
  phase_start=$now
}

# Exact versions: an Alpine release drops a package's old version when it takes a new one, and then this fails and the
# pin is moved on purpose.
# shellcheck disable=SC2046 # one word for each package
apk add --no-cache $(awk '$1 == "apk" { print $2 "=" $3 }' toolchain.lock)
sh scripts/toolchain/apk-set.sh yo-cc
export PATH="/usr/lib/ninja-build/bin:/usr/lib/llvm22/bin:$PATH"
clang --version
phase packages

# musl's malloc takes one lock for every thread and its x86_64 memcpy and memcmp are slow, so both are replaced, as in
# Yo's own static build (scripts/musl-compile.sh). Alpine's clang turns fortify on by default; that is undone too.
FASTMEM=
if [ "$(uname -m)" = x86_64 ]; then
  FASTMEM=$BUILD/fastmem.o
  clang -std=c11 -O2 -fno-builtin -U_FORTIFY_SOURCE -c scripts/musl-fastmem.c -o "$FASTMEM"
  clang -std=c11 -O2 -fno-builtin -U_FORTIFY_SOURCE scripts/musl-fastmem-test.c "$FASTMEM" -static \
    -o "$BUILD/fastmem-test"
  "$BUILD/fastmem-test"
fi
clang -std=c11 -O2 -U_FORTIFY_SOURCE -DMI_BUILD_RELEASE -DMI_MALLOC_OVERRIDE -DMI_LIBC_MUSL=1 -fno-builtin-malloc \
  -I vendor/mimalloc/include -c vendor/mimalloc/src/static.c -o "$BUILD/mimalloc.o"

. scripts/toolchain/yo-cc-options.sh
# -z stack-size: what musl gives a thread, 128 KiB without it and 8 MiB at most. lld optimizes ThinLTO's units in threads.
# shellcheck disable=SC2086 # OPTIONS is a list of options
cmake -G Ninja -S "$SRC/llvm" -B "$BUILD/llvm" $OPTIONS \
  -DCMAKE_C_COMPILER=clang -DCMAKE_CXX_COMPILER=clang++ \
  -DCMAKE_C_FLAGS=-U_FORTIFY_SOURCE -DCMAKE_CXX_FLAGS=-U_FORTIFY_SOURCE \
  -DCMAKE_EXE_LINKER_FLAGS="-static -Wl,-z,stack-size=8388608 $BUILD/mimalloc.o $FASTMEM" \
  -DLLVM_ENABLE_LLD=ON \
  -DLLVM_DEFAULT_TARGET_TRIPLE=$TRIPLE -DLLVM_HOST_TRIPLE=$TRIPLE \
  -DZLIB_LIBRARY=/usr/lib/libz.a -DZLIB_INCLUDE_DIR=/usr/include \
  -DLLVM_TOOL_DSYMUTIL_BUILD=OFF
sort "$BUILD/llvm/tools/llvm-driver/LLVMDriverTools.def"
phase configure
if [ "${YO_CC_CONFIGURE_ONLY:-}" = 1 ]; then exit 0; fi

ninja -C "$BUILD/llvm" -j "$JOBS" llvm-driver clang-resource-headers
phase "compile and link"

MAJOR=$(ls "$BUILD/llvm/lib/clang")
llvm-strip -o "$TREE/bin/yo-cc" "$BUILD/llvm/bin/llvm"
for name in ld.lld ld64.lld lld-link wasm-ld llvm-symbolizer; do ln -s yo-cc "$TREE/bin/$name"; done
mkdir -p "$TREE/lib/clang/$MAJOR"
cp -R "$BUILD/llvm/lib/clang/$MAJOR/include" "$TREE/lib/clang/$MAJOR/"
