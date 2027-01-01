#!/usr/bin/env bash
# check-std-image.sh <compiler> [case...] : the image of std (src/std-image.yo) changes nothing but the time.
#
# <compiler> must be a stage 2 (built by a compiler that writes the table of
# module variables). Linux and macOS. In turn:
#   1. an image is written by `compile`, which serves `check` too, and one by `check`, which
#      serves no `compile`; twice each, by two processes;
#   2. the C of every program below is the same with and without the image, and the image was used,
#      and so are the messages of programs with an error;
#   3. a target, an option, a knob, a std or an executable that the image was not made for is
#      refused: the output is that of a run without an image;
#   4. a damaged file is refused, and two processes that write one image leave one that is whole;
#   5. every option that people use takes the image, or has its reason (check-std-image-flags.sh), and the C with
#      debug information and the LLVM IR are those of a run without it;
#   6. the CLI cases that a loader without a key broke (COMPILE_TIME.md §5.3) hold with the image.
set -u
cd "$(dirname "$0")/.." || exit 2
Y=$(realpath "${1:?usage: check-std-image.sh <compiler> [program...]}")
shift
PROGRAMS=("$@")
[ $# -gt 0 ] || PROGRAMS=(
  a-requires-reports-its-message/fixture/main a-scoped-child-costs-no-cell/fixture/src/main
  afa9b-std-io-calls-allocate-nothing/fixture/main an-unused-module-leaves-the-c-unchanged/fixture/main
  emit-via-yir-starts-and-waits-for-futures/fixture/src/main async-state-machine-pools/fixture/src/main
  contracts-runtime-inherited-steps/fixture/accepts contracts-runtime-inherited-steps/fixture/coroutine-yields
  contracts-runtime-inherited-steps/fixture/yields deep-struct-dag-with-borrows-checks-fast/fixture/opaque-result
  global-allocator-lazy-init/fixture/main global-allocator-tlsf-root/fixture/src/main
  heap-tlsf-threads/fixture/main std-containers-state-their-bound/fixture/main
)
CASES=(
  await-graph-line-under-the-env-var check-and-compile-lower-the-same-caller-of-an-imported-wrapper
  check-generic-extern-called-with-a-callers-binder check-prelude-in-tree check-report check-report-loops
  check-std-import-repair-json check-struct-literal-vs-block heap-page-allocator-is-a-compile-error-on-wasm
  version-dispatch-exit-code yir-lowers-the-drop-function-that-codegen-writes-for-a-cell
  emit-via-yir-lowers-every-instance
  audit-inout-borrow-resolves-a-dot-call-that-omits-a-defaulted-argument
  audit-inout-borrow-lists-collection-writes
)
export YO_MAIN_STACK_MB=${YO_MAIN_STACK_MB:-4096}
unset YO_IMAGE YO_IMAGE_WRITE
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
R=$PWD
STD=$R/std
fail=0
bad() { echo "FAIL $*"; fail=1; }
mkdir "$T/p"
cat > "$T/p/main.yo" <<'YO'
{ println } :: import("std/fmt");
main :: (fn() -> unit)(println("hello"));
export(main);
YO
cat > "$T/p/linux-only.yo" <<'YO'
{ Mimalloc } :: import("std/heap/mimalloc");
global_allocator :: Mimalloc;
main :: (fn() -> unit)({
  _s := `on the heap`;
});
export(main);
YO
cat > "$T/p/bad-type.yo" <<'YO'
{ ArrayList } :: import("std/collections/array-list");
{ String } :: import("std/string");
main :: (fn() -> unit)({
  mut(xs) := ArrayList(String).new();
  xs.push(i32(1));
  (_n : usize) = xs.lenn();
});
export(main);
YO
cat > "$T/p/bad-parse.yo" <<'YO'
main :: (fn() -> unit)({
  _n : usize = usize(1);
});
export(main);
YO
cat > "$T/p/bad-name.yo" <<'YO'
{ nothing_here } :: import("std/fmt");
main :: (fn() -> unit)(println(missing));
export(main);
YO
cat > "$T/p/bad-borrow.yo" <<'YO'
{ println } :: import("std/fmt");
{ String } :: import("std/string");
main :: (fn() -> unit)({
  s := String.from("x");
  r := &s;
  t := s;
  println(r.len() + t.len());
});
export(main);
YO
cat > "$T/p/bad-clause.yo" <<'YO'
half :: (fn(comptime(n) : usize, requires((n % usize(2)) == usize(0))) -> comptime(usize))(n / usize(2));
main :: (fn() -> unit)({
  _h :: half(usize(3));
});
export(main);
YO
cat > "$T/p/bad-clone.yo" <<'YO'
{ ArrayList } :: import("std/collections/array-list");
One :: struct(a : usize);
S :: struct(xs : ArrayList(One));
derive(S, Clone);
main :: (fn() -> unit)({
  a := S(xs : ArrayList(One).new());
  _b := a.clone();
});
export(main);
YO
cat > "$T/p/bad-bound.yo" <<'YO'
{ HashMap } :: import("std/collections/hash-map");
Key :: struct(a : i32);
main :: (fn() -> unit)({
  mut(m) := HashMap(Key, i32).new();
  _ := m.insert(Key(a : i32(1)), i32(1));
});
export(main);
YO
cd "$T" || exit 2
# Every run evaluates: none takes a finished build.
export YO_BUILD_NO_CACHE=1
"$Y" __std-image "$T/compile.img" compile "$T/p/main.yo" --skip-c-compiler --backend c --emit-c-to "$T/w.c" --std-path "$STD" || { echo "FAIL no image for compile"; exit 1; }
"$Y" __std-image "$T/check.img" check "$T/p/main.yo" --std-path "$STD" || { echo "FAIL no image for check"; exit 1; }
ls -l "$T"/*.img

# emit <name> <source> [arg...] : its C, its output and its status, with and without the image
emit() {
  local n=$1 s=$2; shift 2
  "$Y" compile "$s" --skip-c-compiler --backend c --emit-c-to "$T/$n.0.c" --std-path "$STD" "$@" > "$T/$n.0.log" 2>&1; echo "rc=$?" >> "$T/$n.0.log"
  YO_IMAGE="$T/compile.img" YO_IMAGE_VERBOSE=1 "$Y" compile "$s" --skip-c-compiler --backend c --emit-c-to "$T/$n.1.c" --std-path "$STD" "$@" > "$T/$n.1.raw" 2>&1; echo "rc=$?" >> "$T/$n.1.raw"
  grep '^image: ' "$T/$n.1.raw" > "$T/$n.why"
  grep -v '^image: ' "$T/$n.1.raw" | sed "s#$n\.1\.c#$n.0.c#g" > "$T/$n.1.log"
  touch "$T/$n.0.c" "$T/$n.1.c"
  cmp -s "$T/$n.0.c" "$T/$n.1.c" || { bad "$n: the C differs in $(diff "$T/$n.0.c" "$T/$n.1.c" | grep -c '^[<>]') lines"; diff "$T/$n.0.c" "$T/$n.1.c" | head -10; }
  cmp -s "$T/$n.0.log" "$T/$n.1.log" || { bad "$n: the output differs"; diff "$T/$n.0.log" "$T/$n.1.log" | head -10; }
}
used() { grep -q '^image: used$' "$T/$1.why" || bad "$1: the image was not used: $(cat "$T/$1.why")"; }
refused() { if [ ! -s "$T/$1.why" ] || grep -q '^image: used$' "$T/$1.why"; then bad "$1: the image was used"; fi; }

emit println "$T/p/main.yo"; used println
for p in "${PROGRAMS[@]}"; do
  s=$R/tests/cli-cases/$p.yo; [ -f "$p.yo" ] && s=$p.yo
  [ -f "$s" ] || { bad "no $s"; continue; }
  n=${p%%/*}-${p##*/}
  emit "$n" "$s"; used "$n"
done
echo "$((${#PROGRAMS[@]} + 1)) programs"

# A program with an error: the same words with and without the image, from both commands.
for b in bad-parse bad-type bad-name bad-borrow bad-clause bad-clone bad-bound; do
  emit $b "$T/p/$b.yo"; used $b
  grep -q '^rc=0$' "$T/$b.0.log" && bad "$b: it compiles, so the case shows nothing"
  "$Y" check "$T/p/$b.yo" --std-path "$STD" > "$T/$b.2.log" 2>&1; echo "rc=$?" >> "$T/$b.2.log"
  YO_IMAGE="$T/compile.img" YO_IMAGE_VERBOSE=1 "$Y" check "$T/p/$b.yo" --std-path "$STD" > "$T/$b.3.raw" 2>&1; echo "rc=$?" >> "$T/$b.3.raw"
  grep -q '^image: used$' "$T/$b.3.raw" || bad "$b: check did not use the image"
  grep -v '^image: ' "$T/$b.3.raw" > "$T/$b.3.log"
  cmp -s "$T/$b.2.log" "$T/$b.3.log" || { bad "$b: check says something else"; diff "$T/$b.2.log" "$T/$b.3.log" | head -10; }
done

emit wasm "$T/p/linux-only.yo" --target wasm32-wasip1; refused wasm
grep -q '^rc=0$' "$T/wasm.0.log" && bad "wasm: linux-only.yo compiles for wasm, so the case shows nothing"
emit linux "$T/p/linux-only.yo"; used linux
bash "$R/scripts/check-std-image-flags.sh" "$Y" "$T/compile.img" "$STD" || fail=1
emit symbols "$T/p/main.yo" -g; used symbols
for g in "" -g; do
  YO_IMAGE=off "$Y" compile "$T/p/main.yo" $g --cc clang --backend llvm --skip-c-compiler --emit-llvm "$T/ir0$g.ll" --std-path "$STD" > "$T/ir.log" 2>&1 || bad "no LLVM IR $g: $(tail -n 3 "$T/ir.log")"
  YO_IMAGE="$T/compile.img" "$Y" compile "$T/p/main.yo" $g --cc clang --backend llvm --skip-c-compiler --emit-llvm "$T/ir1$g.ll" --std-path "$STD" > "$T/ir.log" 2>&1 || bad "no LLVM IR $g with the image: $(tail -n 3 "$T/ir.log")"
  cmp "$T/ir0$g.ll" "$T/ir1$g.ll" || bad "the LLVM IR differs $g"
done
emit report "$T/p/main.yo" --report; refused report
# What the compiler sets in its own environment before it compiles is no option of evaluation, nor is a name it does not know.
YO_CC_CHECKED=' gcc' YO_TEST_PART=1 YO_DEBUG_ALLOC_VERDICT=1 YO_NAME_OF_ANOTHER_PROGRAM=1 emit own-variables "$T/p/main.yo"; used own-variables
# The CLI cases below run in this environment. Their output cannot say whether the image was used.
YO_SELF_BIN=$Y YO_OFFLINE=1 YO_ORIGINAL_CWD=$T YO_STD=$STD emit harness "$T/p/main.yo"; used harness
YO_BORROW_FACTS_OFF=1 emit knob "$T/p/main.yo"; refused knob
# `yo test` runs a file's tests before it compiles the next file: the second one uses the image too.
mkdir "$T/p/two"; for f in a b; do printf '{ assert } :: import("std/assert");\ntest("%s", {\n  assert((i32(1) + i32(1)) == i32(2), "sum");\n});\n' $f > "$T/p/two/$f.test.yo"; done
YO_IMAGE="$T/compile.img" YO_IMAGE_VERBOSE=1 "$Y" test "$T/p/two" --parallel 1 --verbose --std-path "$STD" > "$T/two.log" 2>&1 || { bad "yo test failed"; tail -5 "$T/two.log"; }
[ "$(grep -c '^image: used$' "$T/two.log")" = 2 ] || { bad "yo test: not both files used the image"; grep '^image: ' "$T/two.log" | head -5; }
# The executable is told by its content: a copy is the same one, one more byte makes another.
Y0=$Y; cp "$Y" "$T/yo-copy"; touch -d 2001-01-01T00:00:00 "$T/yo-copy"; Y=$T/yo-copy; emit copied "$T/p/main.yo"; used copied
echo >> "$T/yo-copy"; emit other-executable "$T/p/main.yo"; refused other-executable; Y=$Y0
# std is told by its content: an image serves a copy of std in another directory, and the messages name that one.
cp -r "$R/std" "$T/std2"; S0=$STD
YO_STD=$T/std2 emit env-std "$T/p/main.yo"; used env-std
STD=$T/std2; emit moved-std "$T/p/main.yo"; used moved-std
for b in "$T"/p/bad-*.yo; do n=moved-$(basename "$b" .yo); emit "$n" "$b"; used "$n"; done
(cd "$R" && emit other-directory "$T/p/bad-bound.yo"; used other-directory; exit $fail) || fail=1
# An installed toolchain: the image lies beside std, and nobody names it.
ln "$T/compile.img" "$T/std2.img"
lies() { YO_IMAGE_VERBOSE=1 "$@" "$Y" check "$T/p/main.yo" --std-path "$T/std2" 2>&1 | grep '^image: '; }
[ "$(lies env)" = "image: used" ] || bad "the image beside std is not used: $(lies env)"
[ -z "$(lies env YO_IMAGE=off)" ] || bad "YO_IMAGE=off: $(lies env YO_IMAGE=off)"
rm "$T/std2.img"
echo '// changed' >> "$T/std2/string/rune.yo"; emit changed-std "$T/p/main.yo"; refused changed-std; STD=$S0

keep=$T/compile.img; mv "$keep" "$T/whole.img"
head -c 1000000 "$T/whole.img" > "$keep"; emit cut "$T/p/main.yo"; refused cut
head -c 100000 /dev/zero > "$keep"; emit zero "$T/p/main.yo"; refused zero
head -c "$(($(wc -c < "$T/whole.img") - 8))" "$T/whole.img" > "$keep"; emit cut-end "$T/p/main.yo"; refused cut-end
rm "$keep"; emit none "$T/p/main.yo"; refused none
mv "$T/check.img" "$keep"; emit check-image "$T/p/main.yo"; refused check-image
mv "$keep" "$T/check.img"; mv "$T/whole.img" "$keep"

# Two processes that write one image: both end well, one image stays, and nothing else.
mkdir "$T/two"
for _ in 1 2; do "$Y" __std-image "$T/two/check.img" check "$T/p/main.yo" --std-path "$STD" > /dev/null 2>&1 & pids="${pids:-} $!"; done
for p in $pids; do wait "$p" || bad "two writers: one failed"; done
[ "$(ls "$T/two")" = check.img ] || bad "two writers left: $(ls "$T/two" | tr '\n' ' ')"
YO_IMAGE="$T/two/check.img" YO_IMAGE_VERBOSE=1 "$Y" check "$T/p/main.yo" --std-path "$STD" 2>&1 | grep -q '^image: used$' || bad "two writers: the image is not used"

# `yo build` takes std for its build file from the image: --list-steps evaluates nothing else. The steps of a build file and the
# message about a wrong one are the same without it.
mkdir -p "$T/b/src" && cp "$T/p/main.yo" "$T/b/src/" && cd "$T/b" || exit 2
printf '[package]\nname = "b"\nversion = "0.1.0"\n' > yo.toml
printf 'build :: import("std/build");\nexe :: build.executable(.{ name : "b", root : "./src/main.yo" });\ninstall :: build.step("install", "all");\ninstall.depend_on(exe);\n' > build.yo
YO_IMAGE="$T/compile.img" "$Y" build --std-path "$STD" > "$T/b.log" 2>&1 || bad "yo build failed: $(tail -n 3 "$T/b.log")"
YO_IMAGE="$T/compile.img" YO_IMAGE_VERBOSE=1 "$Y" build --list-steps --std-path "$STD" 2>&1 | grep -q '^image: used$' || bad "yo build: the image was not used"
for wrong in '' 'broken :: build.executable(.{ name : "c" });'; do
  printf '%s\n' "$wrong" >> build.yo
  "$Y" build --list-steps --std-path "$STD" > "$T/b.0" 2>&1; echo "rc=$?" >> "$T/b.0"
  YO_IMAGE="$T/compile.img" "$Y" build --list-steps --std-path "$STD" > "$T/b.1" 2>&1; echo "rc=$?" >> "$T/b.1"
  cmp -s "$T/b.0" "$T/b.1" || { bad "yo build --list-steps '$wrong': the output differs"; diff "$T/b.0" "$T/b.1" | head -10; }
done
cd "$T" || exit 2

# A build with the image is found by a build without one, and the other way round: what std's files held is in the image.
export YO_CACHE_DIR=$T/cache; unset YO_BUILD_NO_CACHE
shared() { # shared <image or empty> <source> <expected: copied or built>
  YO_IMAGE=$1 "$Y" compile "$2" -o "$T/app" --std-path "$STD" > "$T/shared.log" 2>&1 || bad "a build failed: $(tail -n 3 "$T/shared.log")"
  if grep -q "same build from the shared cache" "$T/shared.log"; then got=copied; else got=built; fi
  [ $got = "$3" ] || bad "a build of ${2##*/} with YO_IMAGE='$1' was $got, not $3"
}
# A program with little C is made sooner than it is found again: with the image it is not shared.
for p in main linux-only; do
  { [ $p = main ] || echo '{ String } :: import("std/string");'
    printf 'text :: "%s";\n' "$(head -c 2200000 /dev/zero | tr '\0' x)"
    sed 's/(println("hello"))/(println(text))/; s/`on the heap`/String.from(text)/' "$T/p/$p.yo"; } > "$T/p/large-$p.yo"
done
shared "$T/compile.img" "$T/p/large-main.yo" built
shared "" "$T/p/large-main.yo" copied
shared "$T/compile.img" "$T/p/large-main.yo" copied
shared "" "$T/p/large-linux-only.yo" built
shared "$T/compile.img" "$T/p/large-linux-only.yo" copied
for _ in 1 2; do shared "$T/compile.img" "$T/p/main.yo" built; done
unset YO_CACHE_DIR

(cd "$R" && YO_SELF_BIN=$Y YO_IMAGE=$T/compile.img scripts/cli-diff-test.sh "${CASES[@]}") > "$T/cases" 2>&1 || bad "the CLI cases with the image: $(grep -E '^ *── ' "$T/cases" | head -20)"
tail -n 1 "$T/cases"
[ $fail = 0 ] && echo "check-std-image: ok"
exit $fail
