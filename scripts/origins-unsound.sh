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
# The programs share processes, because the prelude is nearly all of a check:
# scripts/check-programs.sh checks GROUP of them in one, and one program calls
# the `main` of RUN_GROUP positive controls under ASan. Only a pass rests on a
# shared process: a program that did not end as expected there is checked,
# compiled and run on its own, and that verdict is the one reported.
#
# Usage (from the repository root, the C compiler on PATH — inside the nix
# shell for a tree binary):
#   YO=<yo binary> bash scripts/origins-unsound.sh
#   SHARD=<i>/<n> YO=<yo binary> bash scripts/origins-unsound.sh   # one stripe
#   JOBS=<n>      processes at once (default 2, about 1 GB each)
#   GROUP=1       every program on its own
# SHARD keeps the programs whose index in the byte-sorted list is i modulo n, so
# n runs with i = 0..n-1 cover every program exactly once.

set -uo pipefail

YO=${YO:-yo}
ROOT=$PWD
DIR=tests/origins/unsound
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

JOBS=${JOBS:-2}
export GROUP=${GROUP:-100}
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
done < <(printf '%s\n' "$DIR"/*.yo | LC_ALL=C sort)
[ ${#programs[@]} -gt 0 ] || { echo "origins unsound (G-B): no program selected (SHARD=${SHARD:-})" >&2; exit 1; }
[ "$shard_n" -eq 1 ] || echo "origins unsound (G-B): shard $shard_i/$shard_n, ${#programs[@]} of $idx programs"

expect_of() { sed -n 's/^\/\/ expect: //p' "$1" | head -1; }

# The verdict of a check's log: `accept`, or the first error's code (`none`
# for an error without one).
verdict_of() { # <log>
  local first
  if [ "$(tail -n 1 "$1")" = rc=0 ]; then echo accept; return; fi
  first=$(grep -m1 -oE '^error\[[E0-9]+\]' "$1" | grep -oE 'E[0-9]+')
  echo "${first:-none}"
}

# One program in its own process: prints `pass <id>` or the FAIL line.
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
    # A positive control: check-accept, then compile and run clean under ASan.
    if [ "$got" != accept ]; then
      problem "$id: positive control rejected: $(grep -m1 '^error' "$log")"
      return
    fi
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
# and run under ASan: writes <list>.ok when it ends clean.
run_group() { # <list>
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
  [ "$(asan_run "$list-main.yo" "$list.log")" = RUN-OK ] && cp "$list" "$list.ok"
  return 0
}

export YO ROOT OUT
export -f problem asan_run expect_of verdict_of alone run_group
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
    if [ "$expect" = accept ]; then echo "$prog" >> "$OUT/controls"; else echo "$prog" >> "$OUT/settled"; fi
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
echo "origins unsound (G-B): $pass passed, $fail failed"
[ $fail -eq 0 ]
