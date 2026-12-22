#!/usr/bin/env bash
# The tree's compiler on a project outside this repository, with a cost budget
# (test.yml's `outside-project` job). CI otherwise compiles Yo's own tree only,
# and v0.2.91 shipped with `yo check ./src` about ten times slower on
# markdown-yo while every job was green
# (.github/instructions/testing.instructions.md, "The outside project").
#
#   YO=<compiler> YO_STD=<its std/> bash scripts/check-outside-project.sh
#   ... --measure     report the CPU seconds, enforce no budget (re-baselining)
#
# Fails when `check`, `compile` or `test` fails, or when one of them needs more
# than BUDGET_PERCENT of its baseline CPU seconds. Linux; needs git and clang.
set -euo pipefail

PROJECT_URL=https://github.com/shd101wyy/markdown-yo
# A commit, never a branch: the job measures the compiler, so the program it
# compiles stays fixed.
PROJECT_COMMIT=9da8fd80239c18fcb222484e48f549422e13cedd
# `test(...)` cases at PROJECT_COMMIT: a run that collected none must not pass.
PROJECT_MIN_TESTS=16

# Baselines: user+sys CPU seconds on a GitHub `ubuntu-latest` runner.
BASE_CHECK=0
BASE_COMPILE=0
BASE_TEST=0
# The budget, as a percentage of the baseline.
BUDGET_PERCENT=200

measure=0
if [ "${1:-}" = "--measure" ]; then measure=1; fi

: "${YO:?set YO to the compiler under test}"
: "${YO_STD:?set YO_STD to the std/ of that compiler}"
YO=$(realpath "$YO")
YO_STD=$(realpath "$YO_STD")

work=$(mktemp -d "${TMPDIR:-/tmp}/yo-outside-project.XXXXXX")
trap 'rm -rf "$work"' EXIT
src=$work/project

git init -q "$src"
git -C "$src" fetch -q --depth 1 "$PROJECT_URL" "$PROJECT_COMMIT"
git -C "$src" -c advice.detachedHead=false checkout -q FETCH_HEAD
cd "$src"

# THE COMPILER UNDER TEST MUST BE THE ONE THAT RUNS. The project pins a
# release in .yo-version, and a `yo` of any other version downloads that
# release and hands the command to it: the job would measure an old release
# and stay green. Remove the pin, have `yo` itself say that none governs this
# directory, and (at the end) check that no version was downloaded. The cache
# is this run's own, so it starts empty.
rm -f .yo-version
unset YO_VERSION_DISPATCHED YO_ORIGINAL_CWD
export YO_STD
export YO_CACHE_DIR=$work/cache
# No solver: nothing is fetched, and Z3's time is not in the measurement.
export YO_Z3_PATH=/nonexistent/z3
export YO_MAIN_STACK_MB="${YO_MAIN_STACK_MB:-4096}"

echo "compiler under test: $YO ($("$YO" --version))"
echo "std: $YO_STD"
echo "project: $PROJECT_URL @ $PROJECT_COMMIT"
pin=$("$YO" version)
echo "$pin"
case $pin in
  *"No .yo-version file"*) ;;
  *) echo "::error::a .yo-version pin governs $src: the compiler under test would not run"; exit 1 ;;
esac

ulimit -c 0

# step <name> <baseline seconds> <command...>: run it, print its CPU seconds
# (children included: `compile` and `test` run clang), and hold it to the
# budget. `ulimit -t` is a CPU limit per process, so a runner that is merely
# slow to schedule does not count against it, and a regression is stopped at
# the budget and not after the half hour it would take.
step() {
  local name=$1 base=$2 budget rc=0 user sys real cpu
  shift 2
  budget=$((base * BUDGET_PERCENT / 100))
  echo "== $name: $*"
  (
    if [ "$measure" = 0 ]; then ulimit -S -t "$budget"; fi
    TIMEFORMAT='%U %S %R'
    { time "$@" >"$work/$name.log" 2>&1; } 2>"$work/$name.time"
  ) || rc=$?
  read -r user sys real <"$work/$name.time"
  cpu=$(awk -v u="$user" -v s="$sys" 'BEGIN { printf "%d", u + s + 0.5 }')
  tail -n 40 "$work/$name.log"
  if [ "$measure" = 0 ]; then
    report="$name: $cpu CPU s (user $user, sys $sys, wall $real); baseline $base, budget $budget"
  else
    report="$name: $cpu CPU s (user $user, sys $sys, wall $real)"
  fi
  echo "$report"
  if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then echo "- $report" >>"$GITHUB_STEP_SUMMARY"; fi
  if [ "$measure" = 0 ] && { [ "$rc" = 152 ] || [ "$cpu" -gt "$budget" ]; }; then
    echo "::error::cost regression: '$name' on markdown-yo needs more than $budget CPU s (${BUDGET_PERCENT}% of $base). Profile the compiler on the project; see testing.instructions.md, 'The outside project'."
    exit 1
  fi
  if [ "$rc" != 0 ]; then
    cat "$work/$name.log"
    echo "::error::'$name' on markdown-yo failed (exit $rc) with the tree's compiler"
    exit 1
  fi
}

step check "$BASE_CHECK" "$YO" check ./src
step compile "$BASE_COMPILE" "$YO" compile src/main.yo --cc clang -o "$work/markdown-yo"
"$work/markdown-yo" README.md >"$work/readme.html"
grep -q '<h1' "$work/readme.html" || { echo "::error::the compiled markdown-yo renders README.md without a heading"; exit 1; }
step test "$BASE_TEST" "$YO" test ./tests --parallel 1 --c-compiler clang

passed=$(sed -nE 's/.*\b([0-9]+) passed.*/\1/p' "$work/test.log" | tail -n 1)
if [ "${passed:-0}" -lt "$PROJECT_MIN_TESTS" ]; then
  echo "::error::expected at least $PROJECT_MIN_TESTS passing tests, saw '${passed:-none}'"
  exit 1
fi
if [ -e "$YO_CACHE_DIR/versions" ]; then
  echo "::error::a Yo release was downloaded into $YO_CACHE_DIR/versions: something other than the compiler under test ran"
  exit 1
fi
echo "outside project: ok ($passed tests)"
