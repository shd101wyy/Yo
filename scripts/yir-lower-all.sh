#!/usr/bin/env bash
# CK1's first item (plans/backlog/LOWERED_IR.md §14.4): every body of the
# compiler, the standard library and the language tests lowers to YIR, or is
# counted under a reason plans/backlog/LOAN_FACTS_PASS.md §2 names.
#
# The builder counts each body it meets and prints, when the command ends,
# one line a reason on standard error (src/evaluator/yir-build/build.yo):
#   [yir] lowered: <n>
#   [yir] skipped: <why>: <n>      a reason of §2
#   [yir] unlowered: <head>: <n>   a form no family lowers yet
#   [yir] refused: <n>             a fault of the builder or a validator rule
#   [yir] V8 <class>: <n>          a finding of the validator's report
#                                  (`variant-not-stated` is printed and fails nothing)
#   [yir] holds opaque: <n>        a body that does not suspend and holds an `opaque`
#   [yir] <event>: <n>             what a walk noted (an operand temporary, …)
# and one line a fault, where it happens:
#   [yir] fault <rule>: body <key>: <what> at <position>
# This script runs the legs under YO_YIR=survey, where a fault is printed and
# the run goes on, adds the counts up, prints them by reason and by head, and
# fails when a body was refused or not lowered, when a reason is not one of
# §2's, when the validator found something that tests/yir/V8-KNOWN.tsv does not
# list (or no longer finds what it lists), or when a leg printed no count (the
# knob reached no builder).
#
# Usage (from the repository root):
#   YO=<yo binary> bash scripts/yir-lower-all.sh [options]
#     --only <leg>     src | std | tests (repeatable; default all three)
#     --sum <log>…     run nothing: add up the `[yir]` lines of these logs
#                      (the logs scripts/yir-facts-gate.sh keeps under $OUT,
#                      which are the programs of tests/origins)
#     --pass           the loans pass decides (YO_BORROW_FACTS=pass): the
#                      bodies it has no verdict on, `[yir] pass: no verdict`,
#                      are as many as tests/origins/facts/NO-VERDICT.tsv says
#                      for the leg. More is a body the pass lost, fewer is a
#                      row to lower. The tree checker decides those bodies
#                      (LOAN_FACTS_PASS §8.5), and it goes when every row is 0
#     --report         print the counts and exit 0 whatever they are
#   OUT=<dir>          keep each leg's log there
#   MODE=<value>       the knob's value (default survey)
# The legs: `check ./src`, `check ./std`, and `yo test ./tests` without
# tests/internal and tests/cli-cases (test bodies are evaluated by `yo test`
# only). Each is one process of several GB; run them under a heavy ticket.

set -uo pipefail

YO=${YO:-yo}
MODE=${MODE:-survey}
[ -d src ] && [ -d std ] && [ -d tests ] || { echo "run from the repository root" >&2; exit 2; }

legs=()
logs=()
report=0
pass=0
baseline=tests/origins/facts/NO-VERDICT.tsv
v8_known=tests/yir/V8-KNOWN.tsv
while [ $# -gt 0 ]; do
  case "$1" in
    --only) legs+=("${2:-}"); shift 2 ;;
    --report) report=1; shift ;;
    --pass) pass=1; export YO_BORROW_FACTS=pass; shift ;;
    --sum)
      shift
      while [ $# -gt 0 ] && [ "${1#--}" = "$1" ]; do
        logs+=("$1")
        shift
      done
      [ ${#logs[@]} -gt 0 ] || { echo "--sum needs a log" >&2; exit 2; }
      ;;
    *) echo "unknown option $1" >&2; exit 2 ;;
  esac
done

# Add up the `[yir]` lines of the logs named in the file $2 (one a line) and
# print the report of the leg $1. Exit status: 0 clean, 1 a finding.
sum_logs() { # <name> <list file>
  local name=$1 list=$2
  tr '\n' '\0' <"$list" | xargs -0 cat -- | LC_ALL=C awk -v name="$name" -v v8_known="$v8_known" '
    /^\[yir\] fault / {
      rule = $0
      sub(/^\[yir\] fault /, "", rule)
      sub(/:.*/, "", rule)
      faults[rule]++
      nfault++
      if (nfault <= 20) first[nfault] = $0
      next
    }
    /^\[yir\] V8 [a-z-]+: body / {
      class = $3
      sub(/:$/, "", class)
      file = $5
      sub(/:[0-9]+:[0-9]+#.*/, "", file)
      found[class "\t" file]++
      next
    }
    /^\[yir\] .*: [0-9]+$/ {
      n = $0
      sub(/.*: /, "", n)
      reason = $0
      sub(/^\[yir\] /, "", reason)
      sub(/: [0-9]+$/, "", reason)
      count[reason] += n
      next
    }
    END {
      # The reasons of LOAN_FACTS_PASS §2. `literal` is a closure, `io.async`,
      # `gen` or `coro` literal at its own end: the enclosing body lowers it.
      ok["skipped: compile-time execution"] = 1
      ok["skipped: abstract trial"] = 1
      ok["skipped: no loan"] = 1
      ok["skipped: literal"] = 1
      bad = 0
      for (r in count) {
        if (r == "lowered" || r == "refused" || r ~ /^skipped: / || r ~ /^unlowered: /) bodies += count[r]
        seen = 1
      }
      printf "== %s: %d bodies\n", name, bodies
      if (!seen) {
        printf "  FAIL %s: no `[yir]` count was printed: the knob reached no builder\n", name
        exit 1
      }
      printf "  %-52s %9d\n", "lowered", count["lowered"]
      cmd = "LC_ALL=C sort -t \"\t\" -k1,1nr -k2,2"
      for (r in count) if (r ~ /^skipped: /) printf "%d\t%s\n", count[r], r | cmd
      close(cmd)
      for (r in count) if (r ~ /^skipped: / && !(r in ok)) {
        printf "  FAIL %s: `%s` is not a reason of LOAN_FACTS_PASS §2 (%d bodies)\n", name, r, count[r]
        bad = 1
      }
      if (count["refused"] > 0) {
        printf "  FAIL %s: %d bodies refused\n", name, count["refused"]
        bad = 1
      }
      for (r in count) if (r ~ /^unlowered: /) {
        heads++
        unlowered += count[r]
      }
      if (heads > 0) {
        printf "  FAIL %s: %d bodies not lowered, by head (%d heads):\n", name, unlowered, heads
        for (r in count) if (r ~ /^unlowered: /) printf "%d\t%s\n", count[r], r | cmd
        close(cmd)
        bad = 1
      }
      # What the report of V8 finds is what the list has for the leg, by class and file.
      while ((getline row < v8_known) > 0) if (split(row, f, "\t") == 4 && f[1] == name) known[f[2] "\t" f[3]] = f[4]
      close(v8_known)
      for (k in found) {
        split(k, f, "\t")
        named["V8 " f[1]] += found[k]
        if (found[k] != known[k] + 0) {
          printf "  FAIL %s: V8 %s: %d in %s, and %s has %d\n", name, f[1], found[k], f[2], v8_known, known[k]
          bad = 1
        }
      }
      for (k in known) if (!(k in found)) {
        split(k, f, "\t")
        printf "  FAIL %s: V8 %s: none in %s now: take its row out of %s\n", name, f[1], f[2], v8_known
        bad = 1
      }
      for (r in count) if (r ~ /^V8 /) {
        printf "  %-52s %9d\n", r, count[r]
        if (count[r] != named[r] + 0) {
          printf "  FAIL %s: %s: %d, and the log names %d of them\n", name, r, count[r], named[r]
          bad = 1
        }
      }
      if (count["holds opaque"] > 0) {
        printf "  FAIL %s: %d bodies that do not suspend hold an `opaque`\n", name, count["holds opaque"]
        bad = 1
      }
      if (nfault > 0) {
        printf "  FAIL %s: %d faults, by rule:\n", name, nfault
        for (r in faults) printf "%d\tfault %s\n", faults[r], r | cmd
        close(cmd)
        for (i = 1; i <= 20 && i <= nfault; i++) printf "    %s\n", first[i]
        if (nfault > 20) printf "    … and %d more\n", nfault - 20
        bad = 1
      }
      events = 0
      for (r in count) if (!(r == "lowered" || r == "refused" || r == "holds opaque" || r ~ /^skipped: / || r ~ /^unlowered: / || r ~ /^V8 /)) {
        if (!events) printf "  noted by the walks:\n"
        events = 1
        printf "%d\t%s\n", count[r], r | cmd
      }
      close(cmd)
      exit bad
    }' | awk -F '\t' 'NF == 2 && $1 ~ /^[0-9]+$/ { printf "  %-52s %9d\n", $2, $1; next } { print }'
  return "${PIPESTATUS[2]}"
}

# The bodies of the leg $1 with no verdict of the pass, in its log $2, are as
# many as the baseline says.
check_no_verdict() { # <leg> <log>
  local want have
  want=$(awk -F '\t' -v leg="$1" '$1 == leg { print $2 }' "$baseline")
  have=$(LC_ALL=C awk '/^\[yir\] pass: no verdict: [0-9]+$/ { n += $NF } END { print n + 0 }' "$2")
  if ! [[ "$want" =~ ^[0-9]+$ ]]; then
    echo "  FAIL $1: $baseline has no row for it ($have bodies without a verdict)"
    return 1
  fi
  printf '  %-52s %9d\n' "no verdict of the pass (baseline $want)" "$have"
  [ "$have" -eq "$want" ] && return 0
  if [ "$have" -lt "$want" ]; then
    echo "  FAIL $1: $have bodies without a verdict and $baseline says $want: lower the row"
    return 1
  fi
  echo "  FAIL $1: $have bodies without a verdict and $baseline says $want; by reason:"
  LC_ALL=C sed -n 's/^\[loan-facts\] no verdict on [^ ]*: //p' "$2" | sed 's/ (the checker refuses it)$//' | sort | uniq -c | sort -rn | head -20 | sed 's/^/    /'
  return 1
}

if [ -n "${OUT:-}" ]; then
  mkdir -p "$OUT"
else
  OUT=$(mktemp -d)
  trap 'rm -rf "$OUT"' EXIT
fi

rc=0
if [ ${#logs[@]} -gt 0 ]; then
  printf '%s\n' "${logs[@]}" >"$OUT/sum.list"
  sum_logs "the logs given" "$OUT/sum.list" || rc=1
  [ "$report" -eq 1 ] && exit 0
  exit $rc
fi

[ ${#legs[@]} -gt 0 ] || legs=(src std tests)
for leg in "${legs[@]}"; do
  log="$OUT/$leg.log"
  case "$leg" in
    src) YO_YIR=$MODE "$YO" check ./src --std-path ./std >"$log" 2>&1 ;;
    std) YO_YIR=$MODE "$YO" check ./std --std-path ./std >"$log" 2>&1 ;;
    tests)
      # The leg runs for hours, so one small file first shows that a count
      # comes out at all.
      YO_YIR=$MODE "$YO" test ./tests/assert-eq.test.yo --std-path ./std >"$log" 2>&1
      if ! LC_ALL=C grep -aq '^\[yir\] lowered: [0-9]' "$log"; then
        echo "  FAIL $leg: \`yo test\` of one file prints no \`[yir] lowered: <n>\`; its last lines:"
        tail -5 "$log" | sed 's/^/    /'
        rc=1
        continue
      fi
      YO_YIR=$MODE "$YO" test ./tests --exclude tests/internal --exclude tests/cli-cases --std-path ./std >"$log" 2>&1 ;;
    *) echo "--only is src, std or tests, got '$leg'" >&2; exit 2 ;;
  esac
  leg_rc=$?
  echo "$log" >"$OUT/$leg.list"
  sum_logs "$leg" "$OUT/$leg.list" || rc=1
  [ "$pass" -eq 1 ] && { check_no_verdict "$leg" "$log" || rc=1; }
  if [ "$leg_rc" -ne 0 ]; then
    echo "  FAIL $leg: the command ended with $leg_rc under YO_YIR=$MODE; its last lines:"
    grep -v '^\[yir\] ' "$log" | tail -5 | sed 's/^/    /'
    rc=1
  fi
done
[ "$report" -eq 1 ] && exit 0
exit $rc
