#!/bin/sh
# Proves a `yo-cc` built by scripts/toolchain/build-yo-cc.sh (plans/backlog/BUNDLED_TOOLCHAIN.md §10, stage S0).
#
#   sh scripts/toolchain/prove-yo-cc.sh <toolchain tree> <work dir> <C from a released yo> <image>...
#
# <C from a released yo>: a directory with hello.c and hello-mimalloc.c (`yo compile <x>.yo -t
# x86_64-unknown-linux-musl --emit-c --skip-c-compiler` on scripts/toolchain/proof/<x>.yo).
#
# Each image is a machine with no C compiler, no linker and no C headers (checked), and has no network. The steps run
# there with yo-cc alone against one sysroot: Alpine's musl, which is static. The name `scratch` runs the first steps in
# an image with no file at all, so nothing but the kernel can help. Run from the repository root; needs docker.
#
# YO_C=<file>       also builds Yo itself from the released yo.c, in the first image; that yo has to emit the C the
#                   released yo emits. YO_RELEASED names the directory the release is unpacked in.
# YO_CC_PLAIN=<file> with YO_C, also times the executable that is linked with musl's malloc and memcpy.
set -eu

if [ "${1:-}" = --inside ]; then
  T=/t/bin/yo-cc
  F="--target=x86_64-unknown-linux-musl --sysroot=/s"
  # The flags `yo compile` passes for a static musl program.
  Y="$F -std=c11 -fno-strict-aliasing -fwrapv -w -static"
  cd /o
  fail() { echo "FAIL: $*"; exit 1; }
  is() { [ "$2" = "$3" ] || fail "$1 printed '$2', not '$3'"; echo "ok: $1"; }
  ran() { echo "ok: $1"; }
  # Alpine's `date` has no nanoseconds: no time is printed there.
  timed() {
    name=$1; shift; t0=$(date +%s%N)
    "$@" || fail "$name"
    [ -z "$(date +%N)" ] || echo "time: $name: $((($(date +%s%N) - t0) / 1000000)) ms"
  }

  for t in cc gcc clang c99 tcc ld ld.lld ld.bfd as ar; do
    if command -v $t >/dev/null; then fail "this machine has $t"; fi
  done
  [ ! -e /usr/include/stdio.h ] || fail "this machine has C headers"
  echo "machine: $(. /etc/os-release; echo "$PRETTY_NAME"), kernel $(uname -r)"

  # 1. Compile and link as separate steps, by the executable's own name only.
  $T clang $F -O2 -c /p/hello.c -o hello.o
  $T clang $F -O2 -c /p/add.ll -o add.o
  B=$(dirname "$($T clang $F -print-libgcc-file-name)")
  $T ld.lld -static -o hello-two-steps /s/usr/lib/crt1.o /s/usr/lib/crti.o hello.o add.o \
    --start-group "$B/libclang_rt.builtins.a" /s/usr/lib/libc.a --end-group /s/usr/lib/crtn.o
  WANT="yo-cc 42 3 1.414 22906492245"
  is "C and IR, compiled and linked in two steps" "$(./hello-two-steps)" "$WANT"

  # 2. One command. clang looks for a FILE named ld.lld, in its own directory first, so the tree holds that name as a
  # symbolic link. Without the link, clang does not find the linker that is in the same executable.
  mkdir alone
  cp $T alone/yo-cc
  if alone/yo-cc clang -resource-dir "$(dirname "$(dirname "$B")")" $F -O2 -static /p/hello.c /p/add.ll -lm -pthread -o hello-no-name 2>no-name.log; then
    echo "fact: clang links with no file named ld.lld"
  else
    echo "fact: clang does not link with no file named ld.lld: $(grep -i 'ld\.lld\|execute' no-name.log | head -1)"
  fi
  $T clang $F -O2 -static /p/hello.c /p/add.ll -lm -pthread -o hello-one-step
  is "C and IR, one command, with the link named ld.lld" "$(./hello-one-step)" "$WANT"
  $T clang $F -O2 -flto=thin -static /p/hello.c /p/add.ll -lm -pthread -o hello-lto
  is "C and IR, ThinLTO" "$(./hello-lto)" "$WANT"
  $T clang $F -O2 -static-pie /p/hello.c /p/add.ll -lm -pthread -o hello-pie
  is "C and IR, static-pie" "$(./hello-pie)" "$WANT"

  # 3. The archive tools.
  $T llvm-ar rcs libadd.a add.o
  $T clang $F -static hello.o libadd.a -lm -pthread -o hello-ar
  is "an archive made by llvm-ar" "$(./hello-ar)" "$WANT"
  $T llvm-objcopy --strip-all hello-ar hello-stripped
  is "an executable stripped by llvm-objcopy" "$(./hello-stripped)" "$WANT"
  printf 'LIBRARY k.dll\nEXPORTS\nf\n' >k.def
  $T llvm-dlltool -m i386:x86-64 -d k.def -l libk.a
  ran "an import library from llvm-dlltool ($(wc -c <libk.a) bytes)"

  # 4. The C that a released yo emits.
  timed "the emitted C of hello.yo, -O0, compile and link" $T clang $Y -O0 /c/hello.c -lm -pthread -o yo-hello-O0
  is "the emitted C of hello.yo, -O0" "$(./yo-hello-O0)" "hello 2 16"
  timed "the emitted C of hello.yo, -O2, compile and link" $T clang $Y -O2 /c/hello.c -lm -pthread -o yo-hello
  is "the emitted C of hello.yo, -O2" "$(./yo-hello)" "hello 2 16"
  timed "mimalloc's static.c, -O2" $T clang $Y -O2 -DMI_BUILD_RELEASE -I/m/include -c /m/src/static.c -o mi.o
  $T clang $Y -O2 -I/m/include /c/hello-mimalloc.c mi.o -lm -pthread -o yo-hello-mi
  is "the emitted C of hello-mimalloc.yo, -O2" "$(./yo-hello-mi)" "hello 2 16"

  # 5. The other object formats, with no C library: what lld and the two other targets can do before their sysroots.
  $T clang --target=aarch64-unknown-linux-musl -O2 -ffreestanding -c /p/free.c -o free-arm64.o
  $T ld.lld -static -e entry -o free-arm64 free-arm64.o
  ran "ELF aarch64, linked"
  $T clang --target=wasm32-unknown-unknown -O2 -ffreestanding -c /p/free.c -o free-wasm.o
  $T wasm-ld --no-entry --export=entry -o free.wasm free-wasm.o
  ran "WebAssembly, linked"
  for a in x86_64 aarch64; do
    $T clang --target=$a-w64-mingw32 -O2 -ffreestanding -c /p/free.c -o free-$a.obj
    $T lld-link -subsystem:console -entry:entry -nodefaultlib -out:free-$a.exe free-$a.obj
    ran "PE $a, linked by lld-link"
  done
  $T clang --target=arm64-apple-macos11 -O2 -ffreestanding -c /p/free.c -o free-macos.o
  $T ld64.lld -arch arm64 -platform_version macos 11.0 11.0 -e _entry -lSystem -L/p -o free-macos free-macos.o
  ran "Mach-O arm64, linked by ld64.lld"
  exit 0
fi

# --inside-yo-c: Yo from its published C. The sysroot holds Alpine's static OpenSSL as well.
if [ "${1:-}" = --inside-yo-c ]; then
  F="--target=x86_64-unknown-linux-musl --sysroot=/s -std=c11 -fno-strict-aliasing -fwrapv -w"
  for cc in /t/bin/yo-cc /plain/yo-cc; do
    [ -e $cc ] || continue
    for O in 0 2; do
      s0=$(date +%s)
      $cc clang $F -resource-dir /t/lib/clang/* -O$O -c /yo.c -o /o/yo-O$O.o
      echo "time: yo.c ($(wc -c </yo.c) bytes) with $cc, -O$O: $(($(date +%s) - s0)) s"
    done
  done
  echo "peak memory of this machine: $(($(cat /sys/fs/cgroup/memory.peak) / 1048576)) MB"
  /t/bin/yo-cc clang $F -O2 -DMI_BUILD_RELEASE -I/m/include -c /m/src/static.c -o /o/mi.o
  /t/bin/yo-cc clang $F -static /o/yo-O2.o /o/mi.o -lssl -lcrypto -lm -pthread -o /o/yo
  /o/yo --version
  # The released yo and this one, on one input at one path.
  for yo in /release/bin/yo /o/yo; do
    mkdir "/o/by-$(echo $yo | tr / -)"
    cd "/o/by-$(echo $yo | tr / -)"
    $yo compile /p/hello.yo --std-path /release/std --emit-c --skip-c-compiler -o hello >/dev/null
  done
  cmp /o/by--release-bin-yo/hello.c /o/by--o-yo/hello.c
  echo "ok: yo, built from yo.c by yo-cc, emits the C that the released yo emits"
  exit 0
fi

TREE=$(cd "$1" && pwd)
mkdir -p "$2"
WORK=$(cd "$2" && pwd)
EMITTED=$(cd "$3" && pwd)
shift 3
ALPINE=$(awk '$1 == "alpine" { print $4 "@sha256:" $3 }' toolchain.lock)

# The sysroot: Alpine's musl and the kernel's user headers, as packaged. Stage S1 builds its own.
rm -rf "$WORK/sysroot"
mkdir -p "$WORK/sysroot"
docker run --rm -v "$WORK/sysroot:/s" "$ALPINE" sh -euc \
  "apk add --no-cache -q musl-dev linux-headers; mkdir -p /s/usr/lib; cp -R /usr/include /s/usr/;
   cp /usr/lib/*crt*.o /usr/lib/lib*.a /s/usr/lib/; chown -R $(id -u):$(id -g) /s"

mounts() {
  echo "-v $TREE:/t:ro -v $WORK/sysroot:/s:ro -v $PWD/scripts/toolchain/proof:/p:ro -v $EMITTED:/c:ro \
    -v $PWD/vendor/mimalloc:/m:ro -v $PWD/scripts/toolchain/prove-yo-cc.sh:/prove.sh:ro -v $1:/o"
}

for image in "$@"; do
  echo "::group::$image"
  out=$WORK/out-$(echo "$image" | tr -c 'a-z0-9\n' -)
  rm -rf "$out"
  mkdir -p "$out"
  # shellcheck disable=SC2046 # the mounts are a word list
  if [ "$image" = scratch ]; then
    tar cf - -T /dev/null | docker import - yo-cc-scratch >/dev/null
    run() { docker run --rm --network none --user "$(id -u):$(id -g)" $(mounts "$out") yo-cc-scratch "$@"; }
    run /t/bin/yo-cc clang --target=x86_64-unknown-linux-musl --sysroot=/s -w -O2 -c /c/hello.c -o /o/hello.o
    b=$(run /t/bin/yo-cc clang --target=x86_64-unknown-linux-musl -print-libgcc-file-name)
    run /t/bin/yo-cc ld.lld -static -o /o/hello /s/usr/lib/crt1.o /s/usr/lib/crti.o /o/hello.o \
      --start-group "$b" /s/usr/lib/libc.a --end-group /s/usr/lib/crtn.o
    got=$(run /o/hello)
    [ "$got" = "hello 2 16" ] || { echo "FAIL: '$got'"; exit 1; }
    echo "ok: the emitted C of hello.yo, compiled, linked and run in an image with no file"
  else
    docker run --rm --network none --user "$(id -u):$(id -g)" $(mounts "$out") "$image" sh /prove.sh --inside
  fi
  echo "::endgroup::"
done

if [ -n "${YO_C:-}" ]; then
  echo "::group::yo.c on $1"
  docker run --rm -v "$WORK/sysroot:/s" "$ALPINE" sh -euc \
    "apk add --no-cache -q openssl-dev openssl-libs-static; cp -R /usr/include/openssl /s/usr/include/;
     cp /usr/lib/libssl.a /usr/lib/libcrypto.a /s/usr/lib/; chown -R $(id -u):$(id -g) /s"
  out=$WORK/out-yo-c
  rm -rf "$out"
  mkdir -p "$out" "$WORK/plain"
  if [ -n "${YO_CC_PLAIN:-}" ]; then cp "$YO_CC_PLAIN" "$WORK/plain/yo-cc"; fi
  # shellcheck disable=SC2046 # the mounts are a word list
  docker run --rm --network none --user "$(id -u):$(id -g)" -e HOME=/tmp $(mounts "$out") -v "$WORK/plain:/plain:ro" \
    -v "$(realpath "$YO_C"):/yo.c:ro" -v "$YO_RELEASED:/release:ro" "$1" sh /prove.sh --inside-yo-c
  echo "::endgroup::"
fi
