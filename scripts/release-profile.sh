#!/bin/sh
# Compiles a released compiler with a profile (plans/backlog/COMPILE_TIME.md §7.4): builds the C to count what it runs, runs
# the training programs with that, and builds the same C again with the counts.
#
#   sh scripts/release-profile.sh <output> <clang and its arguments, without -w and -o>
#
# Runs from the repository root, on the machine the output is for. LLVM_PROFDATA names clang's llvm-profdata.
#
# The profile is made from the C that ships, by the clang that compiles it, and is stored nowhere. A profile finds a function
# by its C name and by the shape of its code. Both change with the compiler that wrote the C, and clang says nothing about a
# function whose counts it does not find: a profile of the stage before gained 2% where its own gained 24%. So the script fails
# when the profile does not fit the C, and when the output emits other C than the counting build, which has no profile.
set -eu

OUT=$1
shift
DIR=$OUT.profile
# Of a thousand functions, so many may have no counts that fit. A profile fits every function of the C it was made from.
ALLOWED_PER_MILLE=10

# The training. The gain is measured on other programs: src/ and std/ as a whole, src/main.yo, markdown-yo, a hello.
# `yo test` cannot train: its children leave by _exit, which writes no counts.
CHECKED="async-await rc comptime move-only basic dyn coroutines iterator-combinators closure-capture-list"
EMITTED="closure-impl-fn-capture closure-where-clause-param derive-clone-recursive-enum dyn-box-same-shape-captures
  dyn-throw-double-drop io-async-fsm-multi io-async-closure-generic-method io-spawn-join-handle iter-filter-multi-closure
  gc-traverse-nested-option-string string-build-iterate thread-spawn"

fail() {
  echo "::error::release-profile.sh: $1"
  exit 1
}
# compile <what> <output> <clang...>: the messages go to a file, because the emitted C has thousands of harmless warnings
compile() {
  what=$1 to=$2 start=$(date +%s)
  shift 2
  "$@" -o "$to" 2> "$DIR/clang.log" || {
    grep -A4 'error' "$DIR/clang.log" | head -60
    tail -5 "$DIR/clang.log"
    fail "clang could not compile $what"
  }
  echo "release-profile.sh: $what in $(($(date +%s) - start)) s"
}

# emitting <dir>: the arguments of yo that emit the C of the training programs into <dir>
emitting() {
  mkdir -p "$1"
  for p in $EMITTED; do
    echo "compile tests/codegen-bootstrap/$p.yo --std-path ./std --optimize 2 --skip-c-compiler --backend c --emit-c-to $1/$p.c"
  done
}

rm -rf "$DIR"
mkdir -p "$DIR"
compile "the counting build" "$DIR/yo-count.exe" "$@" -w -fprofile-generate

{
  for t in $CHECKED; do echo "check tests/$t.test.yo --std-path ./std"; done
  emitting "$DIR/counting"
} > "$DIR/programs"
START=$(date +%s)
LLVM_PROFILE_FILE="$DIR/%p.profraw" YO_MAIN_STACK_MB=4096 \
  xargs -P 4 -L 1 "./$DIR/yo-count.exe" < "$DIR/programs" > "$DIR/training.log" 2>&1 || {
  tail -40 "$DIR/training.log"
  fail "a training program failed"
}
WANT=$(($(wc -l < "$DIR/programs")))
GOT=$(($(find "$DIR" -name '*.profraw' | wc -l)))
echo "release-profile.sh: trained with $WANT programs in $(($(date +%s) - START)) s"
[ "$GOT" -ge "$WANT" ] || fail "$WANT programs ran and only $GOT wrote counts"

# Without --sparse, which drops the functions that never ran: clang could not tell them from those the profile does not know.
# shellcheck disable=SC2086 # LLVM_PROFDATA may be two words (xcrun llvm-profdata)
${LLVM_PROFDATA:-llvm-profdata} merge -o "$DIR/counts" "$DIR"/*.profraw
# shellcheck disable=SC2086
KNOWN=$(${LLVM_PROFDATA:-llvm-profdata} show "$DIR/counts" | sed -n 's/^Total functions: *\([0-9]*\).*/\1/p')
[ "${KNOWN:-0}" -ge 1000 ] || fail "the profile knows only ${KNOWN:-0} functions"

compile "the build with the counts" "$OUT" "$@" "-fprofile-use=$DIR/counts" -Wbackend-plugin -mllvm -pgo-warn-missing-function
MISSING=$(grep -c 'no profile data available for function' "$DIR/clang.log" || true)
CHANGED=$(grep -c 'function control flow change detected' "$DIR/clang.log" || true)
echo "release-profile.sh: the profile knows $KNOWN functions; $MISSING of the C are not in it, $CHANGED have another shape"
[ $(((MISSING + CHANGED) * 1000)) -le $((KNOWN * ALLOWED_PER_MILLE)) ] || {
  grep -E 'no profile data available for function|function control flow change detected' "$DIR/clang.log" | cut -c1-200 | head -10
  fail "the profile does not fit the C (more than $ALLOWED_PER_MILLE of 1000 functions)"
}

emitting "$DIR/final" | YO_MAIN_STACK_MB=4096 xargs -P 4 -L 1 "./$OUT" > "$DIR/final.log" 2>&1 || {
  tail -40 "$DIR/final.log"
  fail "$OUT could not emit a training program"
}
for p in $EMITTED; do
  cmp "$DIR/counting/$p.c" "$DIR/final/$p.c" || fail "$OUT emits other C than the build without a profile"
done
echo "release-profile.sh: $OUT emits the C of the build without a profile"
rm -rf "$DIR"
