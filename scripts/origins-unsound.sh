#!/usr/bin/env bash
# G-B, the ASan must-reject programs (plans/backlog/BORROW_CHECKER_COMPLETENESS.md
# §6 G-B): every program in tests/origins/unsound/, tests/origins/accepted/ and
# tests/origins/facts/review/ has a header `// expect: E09xx`, a hole's program, or
# `// expect: accept`, a positive control: a right program, mostly the same shape with
# the invalidating event after the last use. tests/origins/accepted/ holds the right programs
# that the tree borrow checker refused until v0.2.99, each with its issue.
#
# A negative program must FAIL `yo check` with exactly that code. When it does
# not, the program is compiled with --sanitize address and
# RUN: the use-after-free (or ICE) the missing rejection would ship is printed
# beside the missing rejection, so a regression is never silent. A positive
# control is compiled and run under ASan too and must exit 0; one without a `main`,
# or with a header `// not run: issues/<file>`, is checked alone.
#
# Each check has a process of its own: that is the gate. QUICK=1 is a quick
# look while working, about a tenth of the work, and decides nothing: a
# process checks 100 programs (scripts/check-programs.sh says why a verdict
# from there is not one), and one program calls the `main` of 25 positive
# controls under ASan. What does not end as expected there runs again on its own.
#
# Usage (from the repository root, the C compiler on PATH — inside the nix
# shell for a tree binary):
#   YO=<yo binary> bash scripts/origins-unsound.sh
#   SHARD=<i>/<n> YO=<yo binary> bash scripts/origins-unsound.sh   # one stripe
#   JOBS=<n>      processes at once (default 2, about 1 GB each)
#   QUICK=1       the quick look
# SHARD keeps the programs whose index in the byte-sorted list is i modulo n, so
# n runs with i = 0..n-1 cover every program exactly once.

set -uo pipefail

YO=${YO:-yo}
ROOT=$PWD
DIRS=${DIRS:-tests/origins/unsound tests/origins/accepted tests/origins/facts/review}
[ -d tests/origins/unsound ] && [ -d std ] || { echo "run from the repository root" >&2; exit 2; }

shard_i=0
shard_n=1
if [ -n "${SHARD:-}" ]; then
  if ! [[ "$SHARD" =~ ^([0-9]+)/([0-9]+)$ ]] || [ "${BASH_REMATCH[2]}" -lt 1 ] ||
    [ "${BASH_REMATCH[1]}" -ge "${BASH_REMATCH[2]}" ]; then
    echo "SHARD must be <index>/<count> with index < count, got '$SHARD'" >&2
    exit 2
  fi
  shard_i=${BASH_REMATCH[1]}
  shard_n=${BASH_REMATCH[2]}
fi

JOBS=${JOBS:-2}
GROUP=1
[ -z "${QUICK:-}" ] || GROUP=100
export GROUP
RUN_GROUP=${RUN_GROUP:-25}

problem() { echo "  FAIL $1"; }

OUT=$(mktemp -d)
trap 'rm -rf "$OUT"' EXIT

# Compile-and-run one program under ASan; prints the verdict on stdout.
asan_run() { # <program> <log>
  local prog=$1 log=$2 bin
  bin="$OUT/$(basename "$prog" .yo)"
  if ! "$YO" compile "$prog" --std-path "$ROOT/std" --optimize 1 \
      --sanitize address --cc "${YO_CC:-clang}" -o "$bin" >"$log" 2>&1; then
    echo "COMPILE-FAIL"
    return
  fi
  if ! ASAN_OPTIONS=detect_stack_use_after_return=1 "$bin" >"$log.run" 2>&1; then
    echo "RUN-FAIL"
    return
  fi
  echo "RUN-OK"
}

programs=()
idx=0
while IFS= read -r prog; do
  if [ $((idx % shard_n)) -eq "$shard_i" ]; then programs+=("$prog"); fi
  idx=$((idx + 1))
done < <(for dir in $DIRS; do printf '%s\n' "$dir"/*.yo; done | LC_ALL=C sort)
[ ${#programs[@]} -gt 0 ] || { echo "origins unsound (G-B): no program selected (SHARD=${SHARD:-})" >&2; exit 1; }
[ "$shard_n" -eq 1 ] || echo "origins unsound (G-B): shard $shard_i/$shard_n, ${#programs[@]} of $idx programs"

expect_of() { sed -n 's/^\/\/ expect: //p' "$1" | head -1; }
# A program that the C compiler refuses for an open issue says so: `// not run: issues/<file>`.
runs() { grep -q '^main ::' "$1" && ! grep -q '^// not run: issues/' "$1"; }

# The verdict of a check's log: `accept`, or the first error's code (`none`
# for an error without one).
verdict_of() { # <log>
  local first
  if [ "$(tail -n 1 "$1")" = rc=0 ]; then echo accept; return; fi
  first=$(grep -m1 -oE '^error\[[E0-9]+\]' "$1" | grep -oE 'E[0-9]+')
  echo "${first:-none}"
}

# One program, checked in a process of its own: prints `pass <id>` or the FAIL line.
alone() { # <program>
  local prog=$1 id expect log got run
  id=$(basename "$prog" .yo)
  expect=$(expect_of "$prog")
  [ -n "$expect" ] || { problem "$id: no '// expect:' header"; return; }
  log="$OUT/$id.check.log"
  "$YO" check "$prog" --std-path "$ROOT/std" > "$log" 2>&1
  echo "rc=$?" >> "$log"
  got=$(verdict_of "$log")
  if [ "$expect" = accept ]; then
    if [ "$got" != accept ]; then
      problem "$id: positive control rejected: $(grep -m1 '^error' "$log")"
      return
    fi
    runs "$prog" || { echo "pass $id"; return; }
    # A positive control: compile and run clean under ASan.
    run=$(asan_run "$prog" "$OUT/$id.asan.log")
    if [ "$run" != RUN-OK ]; then
      problem "$id: positive control $run under ASan: $(tail -3 "$OUT/$id.asan.log" 2>/dev/null | head -3)"
      return
    fi
  elif [ "$got" != "$expect" ]; then
    # The missing rejection: show what the program does when it runs.
    run=$(asan_run "$prog" "$OUT/$id.asan.log")
    problem "$id: expected $expect, yo check $(tail -n 1 "$log") verdict=$got; compiled+run: $run $(grep -m1 -E 'ERROR: AddressSanitizer|SUMMARY: AddressSanitizer' "$OUT/$id.asan.log" 2>/dev/null)"
    return
  fi
  echo "pass $id"
}

# One program that calls the `main` of each program a file lists, compiled
# and run under ASan: true when it ends clean.
runs_clean() { # <list>
  local list=$1 k=0 prog calls="" arg=""
  case "$list" in *.io.*) arg=io ;; esac
  {
    while IFS= read -r prog; do
      echo "p$k :: import(\"$ROOT/$prog\");"
      calls="$calls  p$k.main($arg);"$'\n'
      k=$((k + 1))
    done < "$list"
    if [ -n "$arg" ]; then echo "main :: (fn(io : Io) -> unit)({"; else echo "main :: (fn() -> unit)({"; fi
    printf '%s  ()\n});\nexport(main);\n' "$calls"
  } > "$list-main.yo"
  [ "$(asan_run "$list-main.yo" "$list.log")" = RUN-OK ]
}

# Adds to <ok> the programs of a list that run clean together; a list that does
# not is halved, down to three programs, which are left to `alone`.
run_group() { # <list> [<ok>]
  local list=$1 ok=${2:-$1.ok} n
  if runs_clean "$list"; then cat "$list" >> "$ok"; return 0; fi
  n=$(grep -c . "$list")
  if [ "$n" -gt 3 ]; then
    head -n $((n / 2)) "$list" > "$list-0"
    tail -n +$((n / 2 + 1)) "$list" > "$list-1"
    run_group "$list-0" "$ok"
    run_group "$list-1" "$ok"
  fi
  return 0
}

export YO ROOT OUT
export -f problem asan_run expect_of runs verdict_of alone runs_clean run_group
each() { xargs -r -P "$JOBS" -I{} bash -c "$1 \"\$1\"" _ {}; }

printf '%s\n' "${programs[@]}" > "$OUT/all"
: > "$OUT/settled"
if [ "$GROUP" -gt 1 ]; then
  while IFS= read -r prog; do printf '%s\t%s\n' "$prog" "$OUT/$(basename "$prog" .yo).shared.log"; done < "$OUT/all" > "$OUT/runs.tsv"
  JOBS=$JOBS bash scripts/check-programs.sh "$OUT/runs.tsv"
  : > "$OUT/controls"
  while IFS=$'\t' read -r prog log; do
    expect=$(expect_of "$prog")
    [ "$(verdict_of "$log")" = "$expect" ] || continue
    if [ "$expect" = accept ] && runs "$prog"; then echo "$prog" >> "$OUT/controls"; else echo "$prog" >> "$OUT/settled"; fi
  done < "$OUT/runs.tsv"
  # A program that names the heap has to be the root module: it runs alone.
  xargs -r grep -L 'global_allocator' < "$OUT/controls" > "$OUT/shared"
  xargs -r grep -lE '^main :: \(fn\(\) -> unit\)' < "$OUT/shared" | split -l "$RUN_GROUP" -a 4 - "$OUT/run.unit."
  xargs -r grep -lE '^main :: \(fn\(io : Io\) -> unit\)' < "$OUT/shared" | split -l "$RUN_GROUP" -a 4 - "$OUT/run.io."
  find "$OUT" -name 'run.*.????' | sort | each run_group
  find "$OUT" -name 'run.*.????.ok' -exec cat {} + >> "$OUT/settled"
fi
grep -vxFf "$OUT/settled" "$OUT/all" > "$OUT/rest"
each alone < "$OUT/rest" > "$OUT/results"

grep -v '^pass ' "$OUT/results"
left=$(grep -c . "$OUT/rest")
[ "$GROUP" -le 1 ] || [ "$left" -eq 0 ] || echo "origins unsound (G-B): $left checked alone: $(xargs -n1 basename < "$OUT/rest" | sed 's/\.yo$//' | head -40 | tr '\n' ' ')"
pass=$(($(grep -c . "$OUT/settled") + $(grep -c '^pass ' "$OUT/results")))
fail=$((${#programs[@]} - pass))
echo "origins unsound (G-B): $pass passed, $fail failed$([ "$GROUP" -le 1 ] || echo " (QUICK: shared processes, this is no gate)")"
[ $fail -eq 0 ]
