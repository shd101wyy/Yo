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
# than BUDGET_PERCENT of its baseline CPU time. Linux; needs git and clang.
set -euo pipefail

PROJECT_URL=https://github.com/shd101wyy/markdown-yo
# A commit, never a branch: the job measures the compiler, so the program it
# compiles stays fixed.
PROJECT_COMMIT=20c6045d15abb5d15cebe454fe07c7adeba320d2
# `test(...)` cases at PROJECT_COMMIT: a run that collected none must not pass.
PROJECT_MIN_TESTS=16

# Baselines, in CALIBRATION UNITS: the CPU time of a step divided by the CPU
# time clang needs for a fixed C file on the same machine (`calibrate` below).
# GitHub's `ubuntu-latest` runners differ by 1.7x in speed; the quotient
# differs by 1.16x. Medians of five runners, 2026-12-22 (testing.instructions.md,
# "The outside project", has the table and how to re-measure).
BASE_CHECK=5.0
BASE_COMPILE=6.2
BASE_TEST=20.5
# The budget, as a percentage of the baseline: passes runner noise, fails
# anything that costs 2.2x or more.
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
fetch() { git -C "$src" fetch -q --depth 1 "$PROJECT_URL" "$PROJECT_COMMIT"; }
fetch || { sleep 10; fetch; } || { sleep 30; fetch; }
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
# The tree's compiler calls no solver. A release before v0.2.92, measured for
# comparison, would fetch Z3 and count its time; this keeps it from both.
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

# calibrate: CPU seconds (user+sys) of one `clang -O2` compile of 1500 small
# generated functions, the mean of three runs. It measures the machine and
# nothing of this repository, so a slower runner raises every budget with it.
calibrate() {
  awk 'BEGIN { for (i = 0; i < 1500; i++) printf "int f%d(int *a,int n){int s=%d;for(int i=0;i<n;i++){s+=a[i]*%d;if(s&1)s^=a[(i*7)%%n];else s-=i;}switch(s&7){case 0:s+=1;break;case 1:s*=3;break;case 2:s^=5;break;default:s-=2;}return s;}\n", i, i, i + 1 }' >"$work/calibration.c"
  (
    TIMEFORMAT='%U %S'
    { time for _ in 1 2 3; do clang -O2 -c "$work/calibration.c" -o "$work/calibration.o"; done; } 2>"$work/calibration.time"
  )
  awk '{ printf "%.2f", ($1 + $2) / 3 }' <(tail -n 1 "$work/calibration.time")
}

unit=$(calibrate)
clang --version | head -n 1
grep -m1 'model name' /proc/cpuinfo || true
summary="calibration: $unit CPU s per unit"
echo "$summary"
if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then echo "- $summary" >>"$GITHUB_STEP_SUMMARY"; fi

# step <name> <baseline units> <command...>: run it, print its CPU seconds
# (children included: `compile` and `test` run clang), and hold it to the
# budget. CPU time, so a runner that is merely slow to schedule does not count
# against it; `ulimit -t` (a limit per process) stops a regression at the
# budget and not after the half hour it would take.
step() {
  local name=$1 base=$2 budget rc=0 user sys real cpu ratio report
  shift 2
  budget=$(awk -v b="$base" -v u="$unit" -v p="$BUDGET_PERCENT" 'BEGIN { printf "%d", b * u * p / 100 + 1 }')
  echo "== $name: $*"
  (
    if [ "$measure" = 0 ]; then ulimit -S -t "$budget"; fi
    TIMEFORMAT='%U %S %R'
    { time "$@" >"$work/$name.log" 2>&1; } 2>"$work/$name.time"
  ) || rc=$?
  # The last line: a shell may report a killed command above the timing.
  read -r user sys real < <(tail -n 1 "$work/$name.time")
  cpu=$(awk -v u="$user" -v s="$sys" 'BEGIN { printf "%.1f", u + s }')
  ratio=$(awk -v c="$cpu" -v u="$unit" 'BEGIN { printf "%.1f", c / u }')
  tail -n 40 "$work/$name.log"
  report="$name: $cpu CPU s = $ratio units (wall ${real} s)"
  if [ "$measure" = 0 ]; then report="$report; baseline $base units, budget $budget CPU s"; fi
  echo "$report"
  if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then echo "- $report" >>"$GITHUB_STEP_SUMMARY"; fi
  # 152 is SIGXCPU: `ulimit -t` stopped it.
  if [ "$measure" = 0 ] && { [ "$rc" = 152 ] || awk -v c="$cpu" -v b="$budget" 'BEGIN { exit !(c > b) }'; }; then
    echo "::error::cost regression: '$name' on markdown-yo needs more than $budget CPU s (${BUDGET_PERCENT}% of $base units of $unit s). Profile the compiler on the project: testing.instructions.md, 'The outside project'."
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
