#!/bin/sh
# G-T, the gate of the bundled toolchain (plans/backlog/BUNDLED_TOOLCHAIN.md §10): Yo and its toolchain on a machine
# with no C compiler, no linker and no C headers.
#
#   sh scripts/toolchain/gate.sh <Yo bundle dir> <toolchain archive> <work dir> <image> <part>
#
# <Yo bundle dir>      bin/yo (static), std/, vendor/ and pack/, as a release lays them out
# <toolchain archive>  yo-toolchain-<id>-<host>.tar.xz
# <image>              debian:stable-slim or an alpine
# <part>               smoke        install, compile, `yo init`, `yo build`, the sanitizers, every target
#                      self         `yo` compiled by itself with the toolchain, and that `yo` checks ./src
#                      suite <I/N>  one part of the language suite and of std's tests
#                      again <N>    the tests with threads, tasks, sockets, processes and clocks, N times
#
# YO_TAG=<tag> with `smoke`: install that release with the install script, over the network, and use its own pin. Without
# it both files are copied in and the network is off.
# Run from the repository root; needs docker.
set -eu

if [ "${1:-}" = --inside ]; then
  part=$2
  fail() { echo "FAIL: $*"; exit 1; }
  is() { [ "$2" = "$3" ] || fail "$1 printed '$2', not '$3'"; echo "ok: $1"; }
  for t in cc gcc clang c99 tcc zig ld ld.lld ld.bfd as ar; do
    if command -v $t >/dev/null; then fail "this machine has $t"; fi
  done
  [ ! -e /usr/include/stdio.h ] || fail "this machine has C headers"
  echo "machine: $(. /etc/os-release; echo "$PRETTY_NAME"), kernel $(uname -r)"
  arch=$(uname -m)
  gnu=$arch-unknown-linux-gnu
  musl=$arch-unknown-linux-musl
  if [ -e "/lib/ld-musl-$arch.so.1" ]; then own=$musl; else own=$gnu; fi
  export HOME=/o/home YO_MAIN_STACK_MB=4096
  mkdir -p "$HOME"

  if [ -n "${YO_TAG:-}" ]; then
    sh /w/scripts/install.sh --version="$YO_TAG" --prefix="$HOME/.local"
  else
    # As the manual says for a machine with no network: the two files, unpacked and installed by hand.
    mkdir -p "$HOME/.local/lib/yo" "$HOME/.local/bin"
    cp -R /yo "$HOME/.local/lib/yo/v0.0.0"
    ln -s "$HOME/.local/lib/yo/v0.0.0/bin/yo" "$HOME/.local/bin/yo"
    if "$HOME/.local/bin/yo" toolchain install /toolchain.tar.xz >/o/install.log 2>&1; then
      echo "ok: yo toolchain install <file>"
    elif grep -q 'no toolchain is published' /o/install.log; then
      # A `yo` from before the archive is published has no pin to check it against.
      echo "fact: this yo pins no toolchain, so the archive is unpacked by hand"
      export YO_TOOLCHAIN_DIR=/toolchain
    else
      cat /o/install.log
      fail "yo toolchain install <file>"
    fi
  fi
  export PATH="$HOME/.local/bin:$PATH"
  echo "toolchain: $(yo toolchain path)"

  case $part in
    smoke)
      cd /o
      cp /w/scripts/toolchain/proof/hello.yo /w/scripts/toolchain/proof/hello-mimalloc.yo .
      # With no --cc: the bundled toolchain is what there is.
      s0=$(date +%s)
      yo compile hello.yo -v -o hello >hello.log
      echo "time: hello.yo, -O0: $(($(date +%s) - s0)) s"
      grep -q -- "--target=$own " hello.log || { cat hello.log; fail "the default target is not $own"; }
      is "yo compile" "$(./hello)" "hello 2 16"
      yo compile hello-mimalloc.yo --optimize 2 -v -o hello-mi >mi.log
      is "yo compile --optimize 2, with mimalloc" "$(./hello-mi)" "hello 2 16"
      grep -q "runtime/$own/mimalloc.o" mi.log || { cat mi.log; fail "the toolchain's mimalloc was not linked"; }
      echo "ok: the toolchain's mimalloc is linked"
      yo compile hello.yo --optimize 2 --emit-chunks 2 -o hello-chunks >/dev/null
      is "yo compile --emit-chunks 2, with ThinLTO" "$(./hello-chunks)" "hello 2 16"
      # A thread of the linker needs more than musl's 128 KiB of stack here.
      cp /w/tests/cli-cases/a-loop-of-200-steps-links-with-thinlto/fixture/main.yo loop.yo
      yo compile loop.yo --backend llvm --optimize 2 -o loop-llvm >/dev/null
      is "a loop of 200 steps, by LLVM" "$(./loop-llvm)" "-1913057280"
      yo compile loop.yo --backend c --emit-chunks 2 --optimize 2 -o loop-c >/dev/null
      is "a loop of 200 steps, by C in two units" "$(./loop-c)" "-1913057280"
      yo compile hello.yo --static-library -o libhello >/dev/null
      [ -s libhello.a ] || fail "no libhello.a"
      echo "ok: yo compile --static-library"

      mkdir project && cd project
      yo init demo >/dev/null 2>&1 || yo init >/dev/null
      d=$(dirname "$(find . -name build.yo | head -1)")
      cd "$d"
      yo build >/o/build.log 2>&1 || { cat /o/build.log; fail "yo build"; }
      exe=$(find yo-out -path '*/bin/*' -type f -perm -100 | head -1)
      "$exe" >/dev/null || fail "the built program"
      echo "ok: yo init, yo build, and the program runs"
      cd /o

      for target in x86_64-unknown-linux-gnu aarch64-unknown-linux-gnu x86_64-unknown-linux-musl aarch64-unknown-linux-musl; do
        yo compile hello.yo --target $target -o "hello-$target" >/dev/null
        case $target in
          "$own" | "$musl") is "a program for $target" "$(./hello-$target)" "hello 2 16" ;;
          *) echo "ok: a program for $target, not run" ;;
        esac
      done

      cat >fault.yo <<'YO'
{ GlobalAllocator } :: import("std/allocator");
{ malloc, free } :: GlobalAllocator;
main :: (fn() -> unit)({
  p := unsafe(malloc(usize(16))).unwrap();
  unsafe(free(.Some(p)));
  unsafe(free(.Some(p)));
});
export(main);
YO
      if [ "$own" = "$gnu" ]; then
        yo compile fault.yo --sanitize address -g -o fault >/dev/null
        if ASAN_SYMBOLIZER_PATH=$(yo toolchain path)/bin/llvm-symbolizer ./fault >fault.log 2>&1; then fail "ASan found nothing"; fi
        grep -q 'double-free' fault.log || { cat fault.log; fail "ASan's report"; }
        grep -q 'fault.c:' fault.log || { cat fault.log; fail "ASan's report has no line"; }
        echo "ok: --sanitize address finds a double free and names the line"
        for s in thread leak; do
          yo compile hello.yo --sanitize $s -o "hello-$s" >/dev/null
          is "--sanitize $s" "$(./hello-$s)" "hello 2 16"
        done
        yo compile hello.yo --backend c --sanitize undefined -o hello-undefined >/dev/null
        is "--sanitize undefined" "$(./hello-undefined)" "hello 2 16"
      else
        if yo compile hello.yo --sanitize address -o no >no.log 2>&1; then fail "--sanitize address on musl was accepted"; fi
        grep -q 'no address sanitizer for musl' no.log || { cat no.log; fail "the error for ASan on musl"; }
        yo compile hello.yo --backend c --sanitize undefined -o hello-undefined >/dev/null
        is "--sanitize undefined" "$(./hello-undefined)" "hello 2 16"
      fi
      ls -l hello hello-mi hello-$gnu hello-$musl
      ;;
    self)
      cp -R /w/src /w/std /w/vendor /w/pack /w/yo.toml /w/yo.lock /w/spec-baseline.tsv /o/
      cd /o
      s0=$(date +%s)
      yo compile src/main.yo --std-path ./std --target "$musl" --skip-c-compiler -o yo2 >/dev/null
      echo "time: the C of src/main.yo: $(($(date +%s) - s0)) s"
      s0=$(date +%s)
      # /ssl: Alpine's static OpenSSL, which is a library of the program and not of the toolchain.
      yo compile src/main.yo --std-path ./std --target "$musl" --optimize 2 -I /ssl/include -L /ssl/lib -l ssl -l crypto -o yo2 >/dev/null
      echo "time: src/main.yo, --optimize 2, whole: $(($(date +%s) - s0)) s"
      ./yo2 check ./src --std-path ./std >check.log 2>&1 || { tail -50 check.log; fail "the yo it built does not check ./src"; }
      echo "ok: yo, built by yo with the bundled toolchain, checks ./src"
      ;;
    suite)
      cp -R /w/tests /w/src /w/std /w/vendor /w/pack /w/scripts /w/yo.toml /w/yo.lock /w/spec-baseline.tsv /w/toolchain.lock /o/
      cd /o
      rc=0
      yo test ./tests --exclude tests/internal --exclude tests/cli-cases --std-path ./std --shard "$3" || rc=1
      yo test ./std --std-path ./std --shard "$3" || rc=1
      exit $rc
      ;;
    again)
      cp -R /w/tests /w/src /w/std /w/vendor /w/pack /w/scripts /w/yo.toml /w/yo.lock /w/spec-baseline.tsv /w/toolchain.lock /o/
      cd /o
      i=0 rc=0
      while [ $i -lt "$3" ]; do
        i=$((i + 1))
        echo "fact: round $i of $3"
        for d in async http io net os process sync sys time; do
          yo test "./tests/$d" --std-path ./std || rc=1
        done
      done
      exit $rc
      ;;
  esac
  exit 0
fi

BUNDLE=$(cd "$1" && pwd)
ARCHIVE=$(realpath "$2")
mkdir -p "$3"
WORK=$(cd "$3" && pwd)
IMAGE=$4
shift 4
ALPINE=$(awk '$1 == "alpine" { print $4 "@sha256:" $3 }' toolchain.lock)

# The machine: git, and OpenSSL's own files for the TLS tests, which bring no C compiler and no C headers. A program for
# Alpine is static, so it needs OpenSSL's static libraries.
case $IMAGE in
  alpine*) prepare="apk add --no-cache -q bash git curl openssl-dev openssl-libs-static pkgconf && apk del -q --no-cache musl-dev 2>/dev/null || true" ;;
  *) prepare="apt-get update -q && apt-get install -q -y --no-install-recommends bash git curl ca-certificates libssl-dev pkgconf" ;;
esac
tag=yo-gate-$(echo "$IMAGE" | tr -c 'a-z0-9\n' - | cut -c1-40)
docker build -q -t "$tag" --network host --build-arg http_proxy --build-arg https_proxy - >/dev/null <<DOCKER
FROM $IMAGE
RUN $prepare
DOCKER

rm -rf "$WORK/o" "$WORK/toolchain" "$WORK/ssl"
mkdir -p "$WORK/o" "$WORK/toolchain" "$WORK/ssl/include" "$WORK/ssl/lib"
tar xf "$ARCHIVE" -C "$WORK/toolchain" --strip-components=1
python3 -I scripts/toolchain/thread-stacks.py --check "$WORK/toolchain/bin/yo-cc"
network=none
if [ -n "${YO_TAG:-}" ]; then network="host -e http_proxy -e https_proxy"; fi
if [ "$1" = self ]; then
  docker run --rm --network host -e http_proxy -e https_proxy -v "$WORK/ssl:/s" "$ALPINE" sh -euc \
    "apk add --no-cache -q openssl-dev openssl-libs-static; cp -R /usr/include/openssl /s/include/;
     cp /usr/lib/libssl.a /usr/lib/libcrypto.a /s/lib/; chown -R $(id -u):$(id -g) /s"
  # The packages Yo itself imports, fetched before the network is off.
  docker run --rm --network host -e http_proxy -e https_proxy --user "$(id -u):$(id -g)" -e HOME=/o/home -w /o \
    -v "$PWD:/w:ro" -v "$BUNDLE:/yo:ro" -v "$WORK/o:/o" "$tag" \
    sh -euc "mkdir -p /o/home; cp /w/yo.toml /w/yo.lock /o/; /yo/bin/yo install"
fi
# ThreadSanitizer starts itself again with no address randomization, and io_uring is what the runtime uses first: docker's
# default profile refuses both.
# shellcheck disable=SC2086 # a list of options
docker run --rm --network $network --security-opt seccomp=unconfined --user "$(id -u):$(id -g)" -e YO_TAG \
  -v "$PWD:/w:ro" -v "$BUNDLE:/yo:ro" -v "$ARCHIVE:/toolchain.tar.xz:ro" -v "$WORK/toolchain:/toolchain:ro" \
  -v "$WORK/ssl:/ssl:ro" -v "$WORK/o:/o" "$tag" sh /w/scripts/toolchain/gate.sh --inside "$@"
