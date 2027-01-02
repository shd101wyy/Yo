#!/bin/sh
# G-T on macOS, the gate of the bundled toolchain (plans/backlog/BUNDLED_TOOLCHAIN.md §10): Yo and its toolchain on a Mac
# with no C compiler and no linker. scripts/toolchain/gate.sh is the Linux half.
#
#   sh scripts/toolchain/gate-macos.sh <Yo bundle dir> <toolchain archive> <work dir> <part>
#
# <Yo bundle dir>      bin/yo, std/, vendor/ and pack/, as a release lays them out
# <toolchain archive>  yo-toolchain-<id>-<host>.tar.xz
# <part>               bare         no SDK either: Linux programs are built, and the error for a macOS one says what to do
#                      cc           yo-cc alone: C, LLVM IR, ThinLTO, archives, debug information, the sanitizers
#                      smoke        `yo compile`, `yo init`, `yo build`, the sanitizers, every target
#                      self         `yo` compiled with the toolchain, and that `yo` checks ./src
#                      suite <I/N>  one part of the language suite and of std's tests
#
# It hides nothing itself and stops when it finds a compiler: `.github/workflows/toolchain.yml` moves Xcode and the
# Command Line Tools away. Apple's SDK is no part of the toolchain (§5.5), so every part but `bare` needs the one of the
# machine: the directory SDKs/ of the Command Line Tools.
#
# YO_C=<file> with `self`: compile this C of src/main.yo, for a machine with too little memory for `yo` to emit it.
# YO_TAG=<tag> with `smoke`: install that release with the install script and its toolchain over the network.
set -eu

BUNDLE=$(cd "$1" && pwd)
ARCHIVE=$(cd "$(dirname "$2")" && pwd)/$(basename "$2")
mkdir -p "$3"
WORK=$(cd "$3" && pwd)
part=$4
REPO=$PWD
fail() { echo "FAIL: $*"; exit 1; }
is() { [ "$2" = "$3" ] || fail "$1 printed '$2', not '$3'"; echo "ok: $1"; }

# Apple's own names in /usr/bin (clang, cc, git) are on every Mac; without the tools behind them they do nothing.
for tools in /Library/Developer/CommandLineTools /Applications/Xcode*.app/Contents/Developer; do
  for t in usr/bin/clang usr/bin/ld Toolchains/XcodeDefault.xctoolchain/usr/bin/clang; do
    [ ! -e "$tools/$t" ] || fail "this machine has $tools/$t"
  done
done
sdk=/Library/Developer/CommandLineTools/SDKs/MacOSX.sdk
if [ "$part" = bare ]; then
  [ ! -e "$sdk" ] || fail "this machine has $sdk"
else
  [ -e "$sdk/usr/lib/libSystem.tbd" ] || fail "this machine has no $sdk"
fi
unset SDKROOT DEVELOPER_DIR
o=$WORK/o-$(echo "$part-${5:-}" | tr -c 'a-z0-9\n' -)
rm -rf "$o"
mkdir -p "$o/bin" "$o/home"
# What a project and the tests ask for besides a compiler. Nothing else of Homebrew is on PATH.
for t in git pkg-config; do
  for p in /opt/homebrew/bin /usr/local/bin; do
    if [ ! -e "$o/bin/$t" ] && [ -x "$p/$t" ]; then ln -s "$p/$t" "$o/bin/$t"; fi
  done
done
export HOME="$o/home" YO_MAIN_STACK_MB=4096 PATH="$o/home/.local/bin:$o/bin:/usr/bin:/bin:/usr/sbin:/sbin"
for t in clang cc gcc ld zig; do
  case $(command -v $t || true) in '' | /usr/bin/*) ;; *) fail "this machine has $(command -v $t)" ;; esac
done
arch=$(uname -m)
case $arch in arm64) larch=aarch64 ;; *) larch=$arch ;; esac
own=$larch-apple-darwin
echo "machine: macOS $(sw_vers -productVersion), $arch, $(sysctl -n hw.ncpu) processors"

if [ -n "${YO_TAG:-}" ]; then
  sh "$REPO/scripts/install.sh" --version="$YO_TAG" --prefix="$HOME/.local" --no-deps
  yo toolchain install
else
  mkdir -p "$HOME/.local/lib/yo" "$HOME/.local/bin"
  cp -R "$BUNDLE" "$HOME/.local/lib/yo/v0.0.0"
  ln -s ../lib/yo/v0.0.0/bin/yo "$HOME/.local/bin/yo"
  # A file that a browser fetched carries this mark, and macOS starts no program that has it and is not notarized.
  cp "$ARCHIVE" "$o/toolchain.tar.xz"
  xattr -w com.apple.quarantine '0081;00000000;Safari;' "$o/toolchain.tar.xz"
  if yo toolchain install "$o/toolchain.tar.xz" >"$o/install.log" 2>&1; then
    echo "ok: yo toolchain install <file>, of a file that a browser marked"
  elif grep -q 'no toolchain is published for\|is not the archive this yo takes' "$o/install.log"; then
    echo "fact: this yo does not pin the archive, so it is unpacked by hand"
    mkdir "$o/toolchain"
    tar xf "$ARCHIVE" -C "$o/toolchain" --strip-components=1
    export YO_TOOLCHAIN_DIR="$o/toolchain"
  else
    cat "$o/install.log"
    fail "yo toolchain install <file>"
  fi
fi
T=$(yo toolchain path)
echo "toolchain: $T"
if xattr "$T/bin/yo-cc" | grep -q quarantine; then fail "yo-cc is quarantined"; fi
codesign --verify "$T/bin/yo-cc" || fail "the signature of yo-cc"
cd "$o"
cp "$REPO/scripts/toolchain/proof/hello.yo" "$REPO/scripts/toolchain/proof/hello-mimalloc.yo" .

linux_programs() {
  for target in x86_64-unknown-linux-gnu aarch64-unknown-linux-gnu x86_64-unknown-linux-musl aarch64-unknown-linux-musl; do
    yo compile hello.yo --target $target -o "hello-$target" >/dev/null
    case $(file -b "hello-$target") in ELF*) echo "ok: a program for $target, not run" ;; *) fail "the program for $target" ;; esac
  done
}

case $part in
  bare)
    linux_programs
    yo compile hello.yo --target "$larch-unknown-linux-musl" --static-library -o libhello >/dev/null
    [ -s libhello.a ] || fail "no libhello.a"
    echo "ok: a static library for Linux"
    if yo compile hello.yo -o hello >no-sdk.log 2>&1; then fail "a macOS program without the SDK"; fi
    grep -q 'xcode-select --install' no-sdk.log || { cat no-sdk.log; fail "the error for a missing SDK"; }
    echo "ok: the error for a missing SDK"
    ;;
  cc)
    P=$REPO/scripts/toolchain/proof
    F="--target=$own -isysroot$sdk"
    cc="$T/bin/yo-cc clang $F"
    WANT="yo-cc 42 3 1.414 22906492245"
    $cc -O2 -c "$P/hello.c" -o hello.o
    $cc -Wno-override-module -O2 -c "$P/add.ll" -o add.o
    $cc hello.o add.o -o hello-two-steps
    is "C and IR, compiled and linked in two steps" "$(./hello-two-steps)" "$WANT"
    $cc -Wno-override-module -O2 "$P/hello.c" "$P/add.ll" -o hello-one-step
    is "C and IR, one command" "$(./hello-one-step)" "$WANT"
    $cc -Wno-override-module -O2 -flto=thin "$P/hello.c" "$P/add.ll" -o hello-lto
    is "C and IR, ThinLTO" "$(./hello-lto)" "$WANT"
    "$T/bin/yo-cc" llvm-ar rcs libadd.a add.o
    $cc hello.o libadd.a -o hello-ar
    is "an archive made by llvm-ar" "$(./hello-ar)" "$WANT"
    $cc -Wno-override-module -g -O1 "$P/hello.c" "$P/add.ll" -o hello-g
    [ -s hello-g.dSYM/Contents/Resources/DWARF/hello-g ] || fail "dsymutil made no debug information"
    is "a program with debug information" "$(./hello-g)" "$WANT"
    for a in aarch64 x86_64; do
      "$T/bin/yo-cc" clang --target=$a-apple-darwin "-isysroot$sdk" -Wno-override-module -O2 "$P/hello.c" "$P/add.ll" -o hello-$a
      case $(file -b hello-$a) in Mach-O*) echo "ok: a program for $a-apple-darwin" ;; *) fail "the program for $a" ;; esac
    done
    for s in address undefined thread; do
      $cc -g -O1 -fsanitize=$s -fno-omit-frame-pointer -DFAULT_$s "$P/faults.c" -o fault-$s
      if ASAN_SYMBOLIZER_PATH=$T/bin/llvm-symbolizer \
        UBSAN_OPTIONS=print_stacktrace=1:halt_on_error=1:external_symbolizer_path=$T/bin/llvm-symbolizer \
        TSAN_OPTIONS=external_symbolizer_path=$T/bin/llvm-symbolizer ./fault-$s >fault-$s.log 2>&1; then
        cat fault-$s.log
        fail "the $s sanitizer found nothing"
      fi
      grep -q "fault_$s.*faults.c:" fault-$s.log || { cat fault-$s.log; fail "the $s sanitizer's report has no line of faults.c"; }
      echo "ok: the $s sanitizer"
    done
    $cc -g -O1 -fsanitize=address -DFAULT_leak "$P/faults.c" -o fault-leak
    if ASAN_OPTIONS=detect_leaks=1 ./fault-leak >fault-leak.log 2>&1; then
      echo "fact: ASan with detect_leaks=1 reports no leak here"
    else
      grep -q 'LeakSanitizer: detected memory leaks' fault-leak.log || { cat fault-leak.log; fail "ASan's leak report"; }
      echo "ok: ASan with detect_leaks=1 finds a leak"
    fi
    ;;
  smoke)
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
    yo compile hello.yo --optimize 2 --emit-chunks 2 -v -o hello-chunks >chunks.log
    is "yo compile --emit-chunks 2, with ThinLTO" "$(./hello-chunks)" "hello 2 16"
    grep -q -- '-cache_path_lto' chunks.log || { cat chunks.log; fail "the units were not linked with ThinLTO and its cache"; }
    yo compile hello.yo --static-library -o libhello >/dev/null
    [ -s libhello.a ] || fail "no libhello.a"
    echo "ok: yo compile --static-library"

    # Where Homebrew on an Intel Mac puts what it installs. Apple's clang looks there, so this one has to.
    if [ -w /usr/local/include ] && [ -w /usr/local/lib ]; then
      trap 'rm -f /usr/local/include/yo_gate_local.h /usr/local/lib/libyo_gate_local.a' EXIT
      echo 'int yo_gate_local(void);' >/usr/local/include/yo_gate_local.h
      echo 'int yo_gate_local(void) { return 42; }' >local.c
      "$T/bin/yo-cc" clang --target=$own "-isysroot$sdk" -c local.c -o local.o
      "$T/bin/yo-cc" llvm-ar rcs /usr/local/lib/libyo_gate_local.a local.o
      cat >local.yo <<'YO'
{ println } :: import("std/fmt");
C :: c_include("<yo_gate_local.h>", yo_gate_local : (fn() -> i32));
main :: (fn() -> unit)({
  println(unsafe(C.yo_gate_local()).to_string());
});
export(main);
YO
      yo compile local.yo -l yo_gate_local -o local >/dev/null
      is "a header and a library in /usr/local" "$(./local)" "42"
    else
      echo "fact: /usr/local/include and /usr/local/lib cannot be written here, so no library of the machine was tried"
    fi

    mkdir project && cd project
    yo init demo >/dev/null 2>&1 || yo init >/dev/null
    cd "$(dirname "$(find . -name build.yo | head -1)")"
    yo build >"$o/build.log" 2>&1 || { cat "$o/build.log"; fail "yo build"; }
    exe=$(find yo-out -path '*/bin/*' -type f -perm -100 | head -1)
    "$exe" >/dev/null || fail "the built program"
    echo "ok: yo init, yo build, and the program runs"
    cd "$o"

    linux_programs
    for a in aarch64 x86_64; do
      yo compile hello.yo --target $a-apple-darwin -o hello-$a >/dev/null
      if [ $a = "$larch" ]; then is "a program for $a-apple-darwin" "$(./hello-$a)" "hello 2 16"; else echo "ok: a program for $a-apple-darwin, not run"; fi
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
    yo compile fault.yo --sanitize address -g -o fault >/dev/null
    if ASAN_SYMBOLIZER_PATH=$T/bin/llvm-symbolizer ./fault >fault.log 2>&1; then fail "ASan found nothing"; fi
    grep -q 'double-free' fault.log || { cat fault.log; fail "ASan's report"; }
    grep -q 'fault.c:' fault.log || { cat fault.log; fail "ASan's report has no line"; }
    echo "ok: --sanitize address finds a double free and names the line"
    for s in thread undefined; do
      yo compile hello.yo --sanitize $s -o "hello-$s" >/dev/null
      is "--sanitize $s" "$(./hello-$s)" "hello 2 16"
    done
    if yo compile hello.yo --sanitize leak -o no >no.log 2>&1; then fail "--sanitize leak was accepted"; fi
    grep -q 'detect_leaks=1' no.log || { cat no.log; fail "the error for --sanitize leak"; }
    echo "ok: the error for --sanitize leak"
    ls -l hello hello-mi
    ;;
  self)
    cp -R "$REPO/src" "$REPO/std" "$REPO/vendor" "$REPO/pack" "$REPO/yo.toml" "$REPO/yo.lock" "$REPO/spec-baseline.tsv" .
    s0=$(date +%s)
    if [ -n "${YO_C:-}" ]; then
      ssl=$(for p in /opt/homebrew /usr/local; do [ ! -e $p/opt/openssl@3 ] || echo $p/opt/openssl@3; done | head -1)
      "$T/bin/yo-cc" clang "--target=$own" "-isysroot$sdk" -std=c11 -fno-strict-aliasing -fwrapv -ffp-contract=off -w -O2 "$YO_C" \
        "-I$ssl/include" "-L$ssl/lib" -lssl -lcrypto -o yo2
      echo "time: the C of src/main.yo ($(wc -c <"$YO_C" | tr -d ' ') bytes), -O2: $(($(date +%s) - s0)) s"
      ./yo2 compile hello.yo --std-path ./std -o hello2 >/dev/null
      is "a program of the yo it built" "$(./hello2)" "hello 2 16"
    else
      yo install >/dev/null
      yo compile src/main.yo --std-path ./std --optimize 2 -o yo2 >/dev/null
      echo "time: src/main.yo, --optimize 2, whole: $(($(date +%s) - s0)) s"
      ./yo2 check ./src --std-path ./std >check.log 2>&1 || { tail -50 check.log; fail "the yo it built does not check ./src"; }
      echo "ok: yo, built by yo with the bundled toolchain, checks ./src"
    fi
    ;;
  suite)
    for f in tests src std vendor pack scripts yo.toml yo.lock spec-baseline.tsv toolchain.lock; do cp -R "$REPO/$f" .; done
    rc=0
    yo test ./tests --exclude tests/internal --exclude tests/cli-cases --std-path ./std --shard "$5" || rc=1
    yo test ./std --std-path ./std --shard "$5" || rc=1
    exit $rc
    ;;
  *) fail "no part $part" ;;
esac
