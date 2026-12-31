#!/bin/sh
# Proves a toolchain put together by scripts/toolchain/assemble.py, on a machine of its host's architecture
# (plans/backlog/BUNDLED_TOOLCHAIN.md §10). scripts/toolchain/gate.sh is the gate of `yo` with it.
#
#   sh scripts/toolchain/prove-yo-cc.sh <toolchain tree> <work dir> <C from a released yo> <image>...
#
# <C from a released yo>: a directory with hello.c and hello-mimalloc.c (`yo compile <x>.yo -t
# <arch>-unknown-linux-musl --emit-c --skip-c-compiler` on scripts/toolchain/proof/<x>.yo).
#
# Each image is a machine with no C compiler, no linker and no C headers (checked), and has no network. The steps run
# there with yo-cc and the toolchain's own C libraries. The name `scratch` runs the first steps in an image with no file
# at all, so nothing but the kernel can help. Run from the repository root; needs docker.
#
# YO_C=<file>       also builds Yo itself from the released yo.c, in the first image; that yo has to emit the C the
#                   released yo emits. YO_RELEASED names the directory the release is unpacked in.
set -eu

if [ "${1:-}" = --inside ]; then
  T=/t/bin/yo-cc
  A=$(uname -m)
  S=/t/sysroot/$A-unknown-linux-musl
  F="--target=$A-unknown-linux-musl --sysroot=$S"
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
  $T clang $F -Wno-override-module -O2 -c /p/add.ll -o add.o
  B=$(dirname "$($T clang $F -print-libgcc-file-name)")
  $T ld.lld -static -o hello-two-steps $S/lib/crt1.o $S/lib/crti.o hello.o add.o \
    --start-group "$B/libclang_rt.builtins.a" $S/lib/libc.a --end-group $S/lib/crtn.o
  WANT="yo-cc 42 3 1.414 22906492245"
  is "C and IR, compiled and linked in two steps" "$(./hello-two-steps)" "$WANT"

  # 2. One command.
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
  $T clang $Y -O2 -I/m/include /c/hello-mimalloc.c /t/runtime/$A-unknown-linux-musl/mimalloc.o -lm -pthread -o yo-hello-shipped
  is "the same with the toolchain's mimalloc" "$(./yo-hello-shipped)" "hello 2 16"

  # 5. Every target it has a C library for. The programs of this machine's glibc run where there is a glibc.
  for target in x86_64-unknown-linux-gnu aarch64-unknown-linux-gnu x86_64-unknown-linux-musl aarch64-unknown-linux-musl; do
    case $target in *-musl) static=-static ;; *) static= ;; esac
    $T clang --target=$target --sysroot=/t/sysroot/$target $static -O2 /p/hello.c /p/add.ll -lm -pthread -o hello-$target
    ran "a program for $target"
  done
  $T clang --target=wasm32-wasip1 --sysroot=/t/sysroot/wasm32-wasip1 -O2 /p/wasi.c -o hello-wasi.wasm
  ran "a program for wasm32-wasip1"
  G="--target=$A-unknown-linux-gnu --sysroot=/t/sysroot/$A-unknown-linux-gnu"
  if ls /lib*/ld-linux-*.so.* /lib/*/libc.so.6 >/dev/null 2>&1; then
    is "the program for this machine's glibc" "$(./hello-$A-unknown-linux-gnu)" "$WANT"
    $T clang $G -O2 -flto=thin /p/hello.c /p/add.ll -lm -pthread -o hello-gnu-lto
    is "the same with ThinLTO" "$(./hello-gnu-lto)" "$WANT"
    $T clang $G -O2 /p/environ.c -o environ
    is "a program that shares environ with glibc" "$(YO=1 ./environ)" "1 2 2"

    # 6. Each sanitizer finds its fault, and names the line.
    for s in address undefined thread memory leak; do
      $T clang $G -g -O1 -fsanitize=$s -fno-omit-frame-pointer -DFAULT_$s /p/faults.c -pthread -o fault-$s
      if ASAN_SYMBOLIZER_PATH=/t/bin/llvm-symbolizer MSAN_SYMBOLIZER_PATH=/t/bin/llvm-symbolizer \
        LSAN_SYMBOLIZER_PATH=/t/bin/llvm-symbolizer UBSAN_OPTIONS=print_stacktrace=1:halt_on_error=1:external_symbolizer_path=/t/bin/llvm-symbolizer \
        TSAN_OPTIONS=external_symbolizer_path=/t/bin/llvm-symbolizer ./fault-$s >fault-$s.log 2>&1; then
        fail "the $s sanitizer found nothing"
      fi
      grep -q "fault_$s.*faults.c:" fault-$s.log || { cat fault-$s.log; fail "the $s sanitizer's report has no line of faults.c"; }
      ran "the $s sanitizer"
    done
  fi
  $T clang $F -static -O1 -fsanitize=undefined -fsanitize-minimal-runtime -fno-sanitize-recover=all -DFAULT_undefined /p/faults.c -o fault-minimal
  if ./fault-minimal 2>fault-minimal.log; then fail "the minimal UBSan found nothing"; fi
  grep -q 'ubsan: ' fault-minimal.log || { cat fault-minimal.log; fail "the minimal UBSan said nothing"; }
  ran "the minimal UBSan of musl"

  # The security fixes of scripts/toolchain/musl/ that a program can show without harm to anything but itself.
  $T clang $F -static -O2 /p/musl-regcomp.c -o musl-regcomp
  ./musl-regcomp || fail "musl lacks the second fix of CVE-2026-107891 (rc $?)"
  ran "regcomp refuses the pattern of CVE-2026-107891"
  $T clang $F -static -O2 /p/musl-netlink.c -o musl-netlink
  rc=0; ./musl-netlink || rc=$?
  case $rc in
    0) ran "musl ignores a forged netlink packet (OVE-20261229-0001)" ;;
    77) echo "fact: the netlink fix of musl was not tried on this machine" ;;
    *) fail "musl lacks the fix of OVE-20261229-0001 (rc $rc)" ;;
  esac

  # 7. The other object formats, with no C library: what lld and the two other targets can do before their sysroots.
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

# --inside-yo-c: Yo from its published C. /ssl holds Alpine's static OpenSSL, the one library the toolchain has not.
if [ "${1:-}" = --inside-yo-c ]; then
  A=$(uname -m)-unknown-linux-musl
  F="--target=$A --sysroot=/t/sysroot/$A -I/ssl/include -L/ssl/lib -std=c11 -fno-strict-aliasing -fwrapv -w"
  for O in 0 2; do
    s0=$(date +%s)
    /t/bin/yo-cc clang $F -O$O -c /yo.c -o /o/yo-O$O.o
    echo "time: yo.c ($(wc -c </yo.c) bytes), -O$O: $(($(date +%s) - s0)) s"
  done
  echo "peak memory of this machine: $(($(cat /sys/fs/cgroup/memory.peak) / 1048576)) MB"
  /t/bin/yo-cc clang $F -O2 -DMI_BUILD_RELEASE -I/m/include -c /m/src/static.c -o /o/mi.o
  /t/bin/yo-cc clang $F -static /o/yo-O2.o /o/mi.o -lssl -lcrypto -lm -pthread -o /o/yo
  /o/yo --version
  # The released yo and this one, on one input at one path.
  for yo in /release/bin/yo /o/yo; do
    mkdir "/o/by-$(echo $yo | tr / -)"
    cd "/o/by-$(echo $yo | tr / -)"
    $yo compile /p/hello.yo --std-path /release/std --backend c --emit-c --skip-c-compiler -o hello >/dev/null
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

mounts() {
  echo "-v $TREE:/t:ro -v $PWD/scripts/toolchain/proof:/p:ro -v $EMITTED:/c:ro \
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
    musl=$(uname -m)-unknown-linux-musl
    s=/t/sysroot/$musl
    run /t/bin/yo-cc clang --target=$musl --sysroot=$s -w -O2 -c /c/hello.c -o /o/hello.o
    b=$(run /t/bin/yo-cc clang --target=$musl -print-libgcc-file-name)
    run /t/bin/yo-cc ld.lld -static -o /o/hello $s/lib/crt1.o $s/lib/crti.o /o/hello.o \
      --start-group "$b" $s/lib/libc.a --end-group $s/lib/crtn.o
    got=$(run /o/hello)
    [ "$got" = "hello 2 16" ] || { echo "FAIL: '$got'"; exit 1; }
    echo "ok: the emitted C of hello.yo, compiled, linked and run in an image with no file"
  else
    # ThreadSanitizer starts itself again with no address randomization, which docker's default profile refuses.
    docker run --rm --network none --security-opt seccomp=unconfined --user "$(id -u):$(id -g)" $(mounts "$out") "$image" \
      sh /prove.sh --inside
  fi
  echo "::endgroup::"
done

if [ -n "${YO_C:-}" ]; then
  echo "::group::yo.c on $1"
  rm -rf "$WORK/ssl"
  mkdir -p "$WORK/ssl/include" "$WORK/ssl/lib"
  docker run --rm -v "$WORK/ssl:/s" "$ALPINE" sh -euc \
    "apk add --no-cache -q openssl-dev openssl-libs-static; cp -R /usr/include/openssl /s/include/;
     cp /usr/lib/libssl.a /usr/lib/libcrypto.a /s/lib/; chown -R $(id -u):$(id -g) /s"
  out=$WORK/out-yo-c
  rm -rf "$out"
  mkdir -p "$out"
  # shellcheck disable=SC2046 # the mounts are a word list
  docker run --rm --network none --user "$(id -u):$(id -g)" -e HOME=/tmp $(mounts "$out") -v "$WORK/ssl:/ssl:ro" \
    -v "$(realpath "$YO_C"):/yo.c:ro" -v "$YO_RELEASED:/release:ro" "$1" sh /prove.sh --inside-yo-c
  echo "::endgroup::"
fi
