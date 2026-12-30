#!/bin/sh
# Builds the C library, the compiler's runtimes and mimalloc for every target the toolchain brings
# (plans/backlog/BUNDLED_TOOLCHAIN.md §5, §6 and §9). Runs INSIDE the Alpine image that toolchain.lock pins, as root,
# from the repository root, with the `yo-cc` of this machine. The result does not depend on the host.
# `.github/workflows/toolchain.yml` is its caller.
#
#   sh scripts/toolchain/build-sysroots.sh <yo-cc tree> <sources dir> <glibc dir> <build dir> <output dir>
#
# <yo-cc tree>    tree/ of scripts/toolchain/build-yo-cc.sh
# <sources dir>   llvm/, musl/, wasi-libc/ and mingw-w64/: the unpacked archives that toolchain.lock pins
# <glibc dir>     the output of scripts/toolchain/build-glibc.sh
#
# Writes into <output dir>, laid out as in the toolchain:
#   common/sysroot/<target>/{include,lib}             the C library
#   common/lib/clang/<major>/lib/<target>/            compiler-rt's builtins and start objects
#   common/runtime/                                   mimalloc for each target (§9)
#   sanitizers/<target>/lib/clang/<major>/            for the hosts of that architecture alone (§6)
set -eu

TREE=$1
SRC=$2
GLIBC=$3
BUILD=$4
OUT=$5
JOBS=${JOBS:-$(nproc)}
PATCHES=$PWD/scripts/toolchain/musl
STUBS=$PWD/scripts/toolchain/glibc-stubs.py
MIMALLOC=$PWD/vendor/mimalloc

# Tools alone: no file of a package goes into the output, so Alpine's current ones do and its next update stops nothing.
# What they were is in the log.
apk add --no-cache -q cmake ninja-build python3 make patch llvm22
apk info -v | LC_ALL=C sort
for t in cc gcc clang ld; do
  if command -v $t >/dev/null; then echo "this image has $t: something could be built by it"; exit 1; fi
done

# The names a build system asks for. Every one is yo-cc.
mkdir -p "$BUILD/bin" "$OUT/common"
cp -a "$TREE" "$BUILD/tree"
for name in clang clang++ llvm-ar llvm-ranlib llvm-dlltool; do ln -sf "$BUILD/tree/bin/yo-cc" "$BUILD/bin/$name"; done
# compiler-rt lists the names its shared sanitizers export with `nm`. Alpine's reads them; it makes no file.
ln -sf /usr/lib/llvm22/bin/llvm-nm "$BUILD/bin/nm"
export PATH="/usr/lib/ninja-build/bin:$BUILD/bin:$PATH"
MAJOR=$(ls "$BUILD/tree/lib/clang")
RESOURCES=$BUILD/tree/lib/clang/$MAJOR
SYSROOT=$OUT/common/sysroot
# No path of this machine in an object.
MAP="-ffile-prefix-map=$SRC=src -ffile-prefix-map=$BUILD=build -ffile-prefix-map=$OUT=out -ffile-prefix-map=$MIMALLOC=mimalloc"

mkdir -p "$BUILD/musl"
cp -R "$SRC/musl/." "$BUILD/musl/"
for p in "$PATCHES"/*.patch; do patch -d "$BUILD/musl" -p1 <"$p"; done

# compiler-rt's cmake, for one target: <source dir> <build dir> <target> <sysroot> <install dir> <options>
runtimes() {
  src=$1 dir=$2 target=$3 sysroot=$4 to=$5
  shift 5
  cmake -G Ninja -S "$src" -B "$dir" --log-level=WARNING \
    -DCMAKE_BUILD_TYPE=Release -DCMAKE_SYSTEM_NAME="${SYSTEM:-Linux}" -DCMAKE_SYSTEM_PROCESSOR="${target%%-*}" \
    -DCMAKE_C_COMPILER="$BUILD/bin/clang" -DCMAKE_CXX_COMPILER="$BUILD/bin/clang++" -DCMAKE_ASM_COMPILER="$BUILD/bin/clang" \
    -DCMAKE_C_COMPILER_TARGET="$target" -DCMAKE_CXX_COMPILER_TARGET="$target" -DCMAKE_ASM_COMPILER_TARGET="$target" \
    -DCMAKE_AR="$BUILD/bin/llvm-ar" -DCMAKE_RANLIB="$BUILD/bin/llvm-ranlib" -DCMAKE_SYSROOT="$sysroot" \
    -DCMAKE_C_FLAGS="$MAP" -DCMAKE_CXX_FLAGS="$MAP ${CXX_ONLY:-}" -DCMAKE_ASM_FLAGS="$MAP" \
    -DLLVM_CMAKE_DIR="$SRC/llvm/llvm/cmake/modules" \
    -DCOMPILER_RT_DEFAULT_TARGET_ONLY=ON -DLLVM_ENABLE_PER_TARGET_RUNTIME_DIR=ON -DCOMPILER_RT_INSTALL_PATH="$to" "$@"
  ninja -C "$dir" -j "$JOBS" install >"$dir.log" || { tail -50 "$dir.log"; exit 1; }
}

builtins() {
  target=$1
  shift
  # Nothing links before the builtins are there, so cmake may only try to compile.
  runtimes "$SRC/llvm/compiler-rt/lib/builtins" "$BUILD/builtins-$target" "$target" "$SYSROOT/$target" "$RESOURCES" \
    -DCMAKE_TRY_COMPILE_TARGET_TYPE=STATIC_LIBRARY "$@"
}

for arch in x86_64 aarch64; do
  # musl, static only.
  target=$arch-unknown-linux-musl
  mkdir -p "$BUILD/musl-$arch"
  (
    cd "$BUILD/musl-$arch"
    CC="clang --target=$target" AR=llvm-ar RANLIB=llvm-ranlib LIBCC=" " CFLAGS="-O2 $MAP" \
      "$BUILD/musl/configure" --target=$arch-linux-musl --prefix=/ --disable-shared >/dev/null
    make -s -j "$JOBS"
    make -s DESTDIR="$SYSROOT/$target" install
  )
  cp -R "$GLIBC/$arch/kernel/." "$SYSROOT/$target/include/"

  # glibc: what build-glibc.sh made, and the stubs.
  target=$arch-unknown-linux-gnu
  root=$SYSROOT/$target
  mkdir -p "$root"
  cp -R "$GLIBC/$arch/include" "$GLIBC/$arch/lib" "$root/"
  python3 -I "$STUBS" "$GLIBC/$arch/symbols" "$BUILD/stubs-$arch"
  for asm in "$BUILD/stubs-$arch"/*.S; do
    so=$(basename "$asm" .S)
    clang --target=$target -nostdlib -shared -fuse-ld=lld -Wl,--hash-style=both -Wl,-soname,"$so" \
      -Wl,--version-script,"${asm%.S}.map" "$asm" -o "$root/lib/$so"
  done
  # The names `-l` asks for. A text file and not a symbolic link, which an archive for Windows could not hold.
  loader=$(basename "$(ls "$root"/lib/ld-linux-*)")
  echo "GROUP ( libc.so.6 libc_nonshared.a AS_NEEDED ( $loader ) )" >"$root/lib/libc.so"
  for l in m:6 pthread:0 dl:2 rt:1 util:1 resolv:2; do
    echo "INPUT ( lib${l%:*}.so.${l#*:} )" >"$root/lib/lib${l%:*}.so"
  done

  for target in $arch-unknown-linux-musl $arch-unknown-linux-gnu; do
    builtins $target -DCOMPILER_RT_BUILD_CRT=ON
  done
done

# WebAssembly. wasi-libc's build asks for the builtins, and the builtins need none of its headers.
target=wasm32-wasip1
SYSTEM=Generic builtins $target -DCOMPILER_RT_BAREMETAL_BUILD=ON -DCOMPILER_RT_OS_DIR=$target
wasi_builtins=$(clang --target=$target -print-libgcc-file-name)
[ -e "$wasi_builtins" ] || { echo "clang looks for $wasi_builtins, which is not there"; find "$RESOURCES/lib"; exit 1; }
cp -R "$SRC/wasi-libc" "$BUILD/wasi-src"
cmake -G Ninja -S "$BUILD/wasi-src" -B "$BUILD/wasi" --log-level=WARNING -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_C_COMPILER="$BUILD/bin/clang" -DCMAKE_AR="$BUILD/bin/llvm-ar" -DCMAKE_RANLIB="$BUILD/bin/llvm-ranlib" \
  -DCMAKE_C_FLAGS="$MAP" -DTARGET_TRIPLE=$target -DBUILTINS_LIB="$wasi_builtins" -DBUILD_SHARED=OFF -DBUILD_TESTS=OFF \
  -DCMAKE_INSTALL_PREFIX="$SYSROOT/$target"
ninja -C "$BUILD/wasi" -j "$JOBS" install >"$BUILD/wasi.log" || { tail -50 "$BUILD/wasi.log"; exit 1; }

# Windows. The two targets share one directory, whose name is Yo's.
MAP="$MAP" JOBS=$JOBS sh scripts/toolchain/build-mingw.sh "$SRC/mingw-w64" "$BUILD/mingw" "$SYSROOT/windows-gnullvm"
for arch in x86_64 aarch64; do
  SYSTEM=Windows runtimes "$SRC/llvm/compiler-rt/lib/builtins" "$BUILD/builtins-$arch-mingw" $arch-w64-mingw32 \
    "$SYSROOT/windows-gnullvm" "$RESOURCES" -DCMAKE_TRY_COMPILE_TARGET_TYPE=STATIC_LIBRARY
done

mkdir -p "$OUT/common/lib/clang/$MAJOR"
cp -R "$RESOURCES/lib" "$OUT/common/lib/clang/$MAJOR/"

# mimalloc, with the flags `yo compile --optimize 2` gives it (src/cli.yo), and a bitcode twin for ThinLTO. `yo` takes
# the object only when its own copy of mimalloc has the hash in source.sha256.
mkdir -p "$OUT/common/runtime/mimalloc"
for target in x86_64-unknown-linux-gnu aarch64-unknown-linux-gnu x86_64-unknown-linux-musl aarch64-unknown-linux-musl \
  x86_64-pc-windows-gnullvm aarch64-pc-windows-gnullvm; do
  dir=$OUT/common/runtime/$target
  mkdir -p "$dir"
  case $target in
    *-gnullvm) at="--target=${target%%-*}-w64-mingw32 --sysroot=$SYSROOT/windows-gnullvm" ;;
    *) at="--target=$target --sysroot=$SYSROOT/$target" ;;
  esac
  for lto in "" thin; do
    # shellcheck disable=SC2086 # lists of options
    clang $at -std=c11 -fno-strict-aliasing -fwrapv -ffp-contract=off -w -O2 \
      ${lto:+-flto=$lto} $MAP -I"$MIMALLOC/include" -DMI_BUILD_RELEASE -c "$MIMALLOC/src/static.c" \
      -o "$dir/mimalloc${lto:+-lto}.o"
  done
done
(cd "$MIMALLOC" && find include src -type f | LC_ALL=C sort | xargs cat | sha256sum | cut -d' ' -f1) \
  >"$OUT/common/runtime/mimalloc/source.sha256"

# The sanitizers of glibc, and the minimal UBSan of musl. They are C++ that uses no C++ library, and there is none.
CXX_ONLY="-nostdlib++ -Wno-unused-command-line-argument"
for arch in x86_64 aarch64; do
  off="-DCOMPILER_RT_BUILD_BUILTINS=OFF -DCOMPILER_RT_BUILD_LIBFUZZER=OFF -DCOMPILER_RT_BUILD_PROFILE=OFF"
  off="$off -DCOMPILER_RT_BUILD_CTX_PROFILE=OFF -DCOMPILER_RT_BUILD_MEMPROF=OFF -DCOMPILER_RT_BUILD_ORC=OFF"
  off="$off -DCOMPILER_RT_BUILD_XRAY=OFF -DCOMPILER_RT_BUILD_GWP_ASAN=OFF -DCOMPILER_RT_INCLUDE_TESTS=OFF"
  off="$off -DCOMPILER_RT_USE_LIBCXX=OFF -DCOMPILER_RT_ENABLE_STATIC_UNWINDER=OFF"
  target=$arch-unknown-linux-gnu
  # shellcheck disable=SC2086 # a list of options
  runtimes "$SRC/llvm/compiler-rt" "$BUILD/san-$target" $target "$SYSROOT/$target" \
    "$OUT/sanitizers/$target/lib/clang/$MAJOR" $off "-DCOMPILER_RT_SANITIZERS_TO_BUILD=asan;msan;tsan;ubsan_minimal"
  # A runtime walks the stack with `_Unwind_Backtrace`, which other toolchains take from gcc's libgcc_s. LLVM's libunwind
  # goes into the runtimes themselves, with names no other library of the program sees.
  mkdir -p "$BUILD/unwind-$arch"
  (
    cd "$BUILD/unwind-$arch"
    clang++ --target=$target --sysroot="$SYSROOT/$target" $CXX_ONLY $MAP -O2 -fPIC -fvisibility=hidden -funwind-tables \
      -fno-exceptions -fno-rtti -std=c++17 -D_LIBUNWIND_IS_NATIVE_ONLY -DNDEBUG -I"$SRC/llvm/libunwind/include" \
      -c "$SRC/llvm/libunwind/src/libunwind.cpp"
    clang --target=$target --sysroot="$SYSROOT/$target" $MAP -O2 -fPIC -fvisibility=hidden -funwind-tables \
      -D_LIBUNWIND_IS_NATIVE_ONLY -DNDEBUG -D_GNU_SOURCE -I"$SRC/llvm/libunwind/include" \
      -c "$SRC"/llvm/libunwind/src/UnwindLevel1.c "$SRC"/llvm/libunwind/src/UnwindLevel1-gcc-ext.c \
      "$SRC"/llvm/libunwind/src/UnwindRegistersSave.S "$SRC"/llvm/libunwind/src/UnwindRegistersRestore.S
    for s in asan lsan msan tsan ubsan_standalone; do
      llvm-ar rcs "$OUT/sanitizers/$target/lib/clang/$MAJOR/lib/$target/libclang_rt.$s.a" ./*.o
    done
  )
  target=$arch-unknown-linux-musl
  # shellcheck disable=SC2086 # a list of options
  runtimes "$SRC/llvm/compiler-rt" "$BUILD/san-$target" $target "$SYSROOT/$target" \
    "$OUT/sanitizers/$target/lib/clang/$MAJOR" $off "-DCOMPILER_RT_SANITIZERS_TO_BUILD=ubsan_minimal"
done
# What no link of ours asks for: the shared variants (clang links the static ones by default), the statistics runtime and
# the deadlock detector's own library, and on musl everything but the minimal UBSan.
find "$OUT/sanitizers" \( -name '*.so' -o -name '*rt.stats*' -o -name '*rt.dd.a' \) -delete
find "$OUT"/sanitizers/*-musl -name 'libclang_rt.*' ! -name '*ubsan_minimal*' -delete
if [ -n "${OWNER:-}" ]; then chown -R "$OWNER" "$OUT"; fi
du -sh "$OUT"/common/* "$OUT"/common/sysroot/* "$OUT"/sanitizers/*
