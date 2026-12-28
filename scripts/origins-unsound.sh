#!/usr/bin/env bash
# G-B, the ASan must-reject directory (plans/backlog/BORROW_CHECKER_COMPLETENESS.md
# §6 G-B): every program in tests/origins/unsound/ is a hole's program with a
# header `// expect: E09xx` (or `// expect: accept` for a positive control, the
# same shape with the invalidating event after the last use).
#
# A negative program must FAIL `yo check` with exactly that code. When it does
# not, the program is compiled with --sanitize address and
# RUN: the use-after-free (or ICE) the missing rejection would ship is printed
# beside the missing rejection, so a regression is never silent. A positive
# control is compiled and run under ASan too and must exit 0.
#
# Every program is checked twice: with the loan-facts pass alone
# (YO_BORROW_FACTS=pass), which is what the header speaks of, and as a user has it,
# where the tree checker must accept too (plans/backlog/LOAN_FACTS_PASS.md §8.5). A
# negative program must fail both; the tree checker may refuse another body of it
# first, with another code. A program that the tree checker
# refuses and the pass accepts has a row in tests/origins/BOTH-REFUSE.tsv: a positive
# control is a false refusal that ends with the tree checker, a negative program is a
# hole of the pass that must be closed first. A row that is not true any more fails.
#
# Usage (from the repository root, the C compiler on PATH — inside the nix
# shell for a tree binary):
#   YO=<yo binary> bash scripts/origins-unsound.sh
#   SHARD=<i>/<n> YO=<yo binary> bash scripts/origins-unsound.sh   # CI: one stripe
# SHARD keeps the programs whose index in the byte-sorted list is i modulo n, so
# n runs with i = 0..n-1 cover every program exactly once (test.yml's
# origins-corpus job runs the stripes on separate runners).
# Each check is two `yo check` of a small program; the ASan leg runs only for
# a program that passes its `yo check` (a missing rejection) and for the
# positive controls.

set -uo pipefail

YO=${YO:-yo}
ROOT=$PWD
DIR=tests/origins/unsound
BOTH=tests/origins/BOTH-REFUSE.tsv
[ -d "$DIR" ] && [ -d std ] || { echo "run from the repository root" >&2; exit 2; }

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

fail=0
pass=0
problem() { echo "  FAIL $1"; fail=$((fail + 1)); }

OUT=$(mktemp -d)
trap 'rm -rf "$OUT"' EXIT

# `yo check` of a program as a user has it; prints `accept` or the first error's code.
as_a_user() { # <program> <log>
  if env -u YO_BORROW_FACTS "$YO" check "$1" --std-path "$ROOT/std" > "$2" 2>&1; then echo accept; return; fi
  grep -m1 -oE '^error\[[E0-9]+\]' "$2" | grep -oE 'E[0-9]+' || echo "an error with no code"
}

# Compile-and-run one program under ASan; prints the verdict on stdout.
asan_run() { # <program> <log>
  local prog=$1 log=$2 bin
  bin="$OUT/$(basename "$prog" .yo)"
  if ! YO_BORROW_FACTS=pass "$YO" compile "$prog" --std-path "$ROOT/std" --optimize 1 \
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
done < <(printf '%s\n' "$DIR"/*.yo | LC_ALL=C sort)
[ ${#programs[@]} -gt 0 ] || { echo "origins unsound (G-B): no program selected (SHARD=${SHARD:-})" >&2; exit 1; }
[ "$shard_n" -eq 1 ] || echo "origins unsound (G-B): shard $shard_i/$shard_n, ${#programs[@]} of $idx programs"

for prog in "${programs[@]}"; do
  id=$(basename "$prog" .yo)
  expect=$(sed -n 's/^\/\/ expect: //p' "$prog" | head -1)
  [ -n "$expect" ] || { problem "$id: no '// expect:' header"; continue; }
  listed=$(awk -F'\t' -v id="unsound/$id" '$1 == id { print $2 }' "$BOTH")
  log="$OUT/$id.check.log"
  YO_BORROW_FACTS=pass "$YO" check "$prog" --std-path "$ROOT/std" > "$log" 2>&1
  rc=$?
  first=$(grep -m1 -oE '^error\[[E0-9]+\]' "$log" | grep -oE 'E[0-9]+')
  if [ "$expect" = accept ]; then
    # A positive control: check-accept, then compile and run clean under ASan.
    if [ $rc -ne 0 ]; then
      problem "$id: positive control rejected: $(grep -m1 '^error' "$log")"
      continue
    fi
    user=$(as_a_user "$prog" "$OUT/$id.user.log")
    if [ "$user" != "${listed:-accept}" ]; then
      problem "$id: with both checkers: $user, where $BOTH says ${listed:-nothing}"
      continue
    fi
    verdict=$(asan_run "$prog" "$OUT/$id.asan.log")
    if [ "$verdict" = RUN-OK ]; then
      pass=$((pass + 1))
    else
      problem "$id: positive control $verdict under ASan: $(tail -3 "$OUT/$id.asan.log" 2>/dev/null | head -3)"
    fi
  else
    if [ -n "$listed" ]; then
      # A hole of the pass alone, which the tree checker closes.
      user=$(as_a_user "$prog" "$OUT/$id.user.log")
      if [ $rc -eq 0 ] && [ "$user" = "$expect" ]; then
        pass=$((pass + 1))
      else
        problem "$id: listed in $BOTH; the pass alone: rc=$rc first='${first:-none}', with both checkers: $user, expected $expect"
      fi
      continue
    fi
    if [ $rc -eq 0 ] || [ "$first" != "$expect" ]; then
      # The missing rejection: show what the program does when it runs.
      verdict=$(asan_run "$prog" "$OUT/$id.asan.log")
      problem "$id: expected $expect, yo check rc=$rc first='${first:-none}'; compiled+run: $verdict $(grep -m1 -E 'ERROR: AddressSanitizer|SUMMARY: AddressSanitizer' "$OUT/$id.asan.log" 2>/dev/null)"
      continue
    fi
    user=$(as_a_user "$prog" "$OUT/$id.user.log")
    if [ "$user" = accept ]; then
      problem "$id: expected $expect, and both checkers together accept it"
      continue
    fi
    pass=$((pass + 1))
  fi
done

echo "origins unsound (G-B): $pass passed, $fail failed"
[ $fail -eq 0 ]
