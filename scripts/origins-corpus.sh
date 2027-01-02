#!/usr/bin/env bash
# Decision 43's negative-test corpus runner (plans/backlog/REFERENCES_AND_ORIGINS.md
# §8, phase N0). Each row of tests/origins/corpus.tsv names a Yo program,
# tests/origins/corpus/<id>.yo, spelled in the origin syntax decision 43 will
# land, and the same row encoded in the reference checker's toy language
# (tests/origins/model-corpus.test.yo, which the language suite runs).
#
# The programs are plain `.yo` files, never `.test.yo`, so `yo test ./tests`
# never runs them: most of them cannot pass before N1/N2. This script is their
# gate.
#
# Manifest columns (tab-separated, `#` lines are comments):
#   id      the row; the fixture is tests/origins/corpus/<id>.yo
#   anchor  the plan section the row tests
#   kind    neg (the program is unsound or ill-typed under O1–O10) | pos (a control)
#   phase   N1 | N2 | N3: the phase whose gate the row joins (N2 = first-class
#           storage; N3 = a std API or the `Future(T, p)` spelling it needs)
#   expect  the verdict once the rules land, as the reference checker returns it:
#           ACCEPT, an existing code (E0901 E0909 E0910 E0911 E0912 E0919), or a
#           rule the plan names but has not numbered yet (WF_SELF, WF_UNDECLARED,
#           ORIGIN_MISMATCH, UNION, TYPE (a type error, E0601); `@spec` = inside a
#           generic specialization).
#           A rule may name the code it is decided to raise after a `/`:
#           `UNION/E0923` (a per-call parameter's origin outside the holder's)
#           or `UNION/E0912` (a body local's), VERDICTS-37 Q2's split; the
#           model test spells the rule alone.
#   today   what `yo check` does with the program now: `accept`, or
#           `<code>|<text>` where <code> is the first error's code (`-` when it
#           has none) and <text> a fixed string that first error's message
#           contains (its `error` line through the line before the next one)
#
# Modes:
#   today   (default; the N0 gate) every row behaves as its `today` column says.
#           A row that changes is either progress (re-record it) or a regression.
#   target  (the N1/N2 gates) every row whose phase is in $PHASES behaves as its
#           `expect` column says. A plan-named rule passes on any rejection until
#           N1 numbers it: add its code to RULE_CODES below then.
# Both modes first cross-check the manifest against the fixtures and against
# the model test's `verdict("<id>", …, "<expect>")` calls.
#
# Usage (from the repository root):
#   YO=<yo binary> bash scripts/origins-corpus.sh [today|target]
#   PHASES="N1" YO=... bash scripts/origins-corpus.sh target
# JOBS=<n> programs at once (default 2), each in a process of its own. QUICK=1 is a
# quick look and no gate: they share processes (scripts/check-programs.sh), and a
# row that does not behave as the manifest says is checked again on its own.

set -uo pipefail

MODE=${1:-today}
YO=${YO:-yo}
# The rows speak of the loan-facts pass, without the tree checker beside it
# (plans/backlog/LOAN_FACTS_PASS.md §8.5).
export YO_BORROW_FACTS=${YO_BORROW_FACTS:-pass}
PHASES=${PHASES:-"N1 N2 N3"}
MANIFEST=tests/origins/corpus.tsv
CORPUS=tests/origins/corpus
MODEL_TEST=tests/origins/model-corpus.test.yo
[ -f "$MANIFEST" ] && [ -d std ] || { echo "run from the repository root" >&2; exit 2; }
case "$MODE" in today | target) ;; *) echo "mode is today or target, got $MODE" >&2; exit 2 ;; esac

# The codes N1/N2 assign to the rules the plan names but has not numbered.
# Empty means "any rejection" (the row cannot be checked more precisely yet).
declare -A RULE_CODES=([WF_SELF]="E0924" [WF_UNDECLARED]="" [ORIGIN_MISMATCH]="E0923" [UNION]="" [TYPE]="E0601")

fail=0
problem() { echo "  FAIL $1"; fail=$((fail + 1)); }

# --- cross-checks -----------------------------------------------------------
ids=$(grep -v '^#' "$MANIFEST" | awk -F'\t' 'NF { print $1 }')
for f in "$CORPUS"/*.yo; do
  id=$(basename "$f" .yo)
  grep -qx "$id" <<<"$ids" || problem "$id: fixture has no manifest row"
done
model=$(perl -0777 -ne 'while (/verdict\(\s*"([a-z0-9-]+)",.*?"([A-Za-z0-9_@]+)"\s*\)\s*;/sg) { print "$1\t$2\n" }' "$MODEL_TEST")
while IFS=$'\t' read -r id anchor kind phase expect today; do
  [ -z "$id" ] && continue
  case "$id" in \#*) continue ;; esac
  [ -f "$CORPUS/$id.yo" ] || problem "$id: no fixture $CORPUS/$id.yo"
  got=$(awk -F'\t' -v id="$id" '$1 == id { print $2 }' <<<"$model")
  [ "$got" = "${expect%%/*}" ] || problem "$id: the model test expects '${got:-nothing}', the manifest '$expect'"
  case "$kind" in neg) [ "$expect" != ACCEPT ] || problem "$id: a neg row expects ACCEPT" ;; pos) [ "$expect" = ACCEPT ] || problem "$id: a pos row expects $expect" ;; *) problem "$id: kind '$kind'" ;; esac
done < <(grep -v '^#' "$MANIFEST")
mcount=$(wc -l <<<"$model" | tr -d ' ')
rcount=$(wc -l <<<"$ids" | tr -d ' ')
[ "$mcount" = "$rcount" ] || problem "the model test has $mcount verdicts, the manifest $rcount rows"

# --- the programs -----------------------------------------------------------
OUT=$(mktemp -d)
trap 'rm -rf "$OUT"' EXIT
pass=0
RUNS="$OUT/runs.tsv"
while IFS=$'\t' read -r id _anchor _kind phase _rest; do
  case "$id" in '' | \#*) continue ;; esac
  [ "$MODE" = today ] || grep -qw -- "$phase" <<<"$PHASES" || continue
  [ -f "$CORPUS/$id.yo" ] && printf '%s\t%s\n' "$CORPUS/$id.yo" "$OUT/$id.log" >> "$RUNS"
done < "$MANIFEST"
GROUP=1
[ -z "${QUICK:-}" ] || GROUP=100
[ ! -s "$RUNS" ] || YO=$YO GROUP=$GROUP bash scripts/check-programs.sh "$RUNS"

# Prints why the log of a row is not what the manifest says, or nothing.
judge() { # <id> <expect> <today> <log>
  local id=$1 expect=$2 today=$3 log=$4 rc first block code text want rule
  rc=$(sed -n '$s/^rc=//p' "$log")
  first=$(grep -m1 -oE '^error(\[E[0-9]+\])?' "$log" | sed -E 's/^error\[?//; s/\]$//')
  # The first diagnostic: its `error` line through the line before the next one.
  block=$(awk '/^error/ { n++ } n == 1' "$log")
  if [ "$MODE" = today ]; then
    if [ "$today" = accept ]; then
      [ "$rc" = 0 ] || echo "$id: recorded as accepted today, check rc=$rc: $(grep -m1 '^error' "$log")"
      return
    fi
    code=${today%%|*}
    text=${today#*|}
    if [ "$rc" = 0 ]; then
      echo "$id: recorded as rejected today ($today), check accepted it"
    elif [ "$first" != "${code#-}" ]; then
      echo "$id: today's first error is '${first:-uncoded}', recorded '$code': $(grep -m1 '^error' "$log")"
    elif ! grep -qF -- "$text" <<<"$block"; then
      echo "$id: today's first error no longer says '$text': $(grep -m1 '^error' "$log")"
    fi
    return
  fi
  case "$expect" in
    ACCEPT)
      [ "$rc" = 0 ] || echo "$id: expected accepted, check rc=$rc: $(grep -m1 '^error' "$log")" ;;
    E[0-9]*)
      want=${expect%@spec}
      { [ "$rc" != 0 ] && [ "$first" = "$want" ]; } || echo "$id: expected $expect, got rc=$rc first='${first:-none}'" ;;
    *)
      rule=${expect%@spec}
      rule=${rule%%/*}
      want=${RULE_CODES[$rule]-}
      case "$expect" in */*) want=${expect#*/}; want=${want%@spec} ;; esac
      { [ "$rc" != 0 ] && { [ -z "$want" ] || [ "$first" = "$want" ]; }; } || echo "$id: expected $expect${want:+ ($want)}, got rc=$rc first='${first:-none}'" ;;
  esac
}

while IFS=$'\t' read -r id anchor kind phase expect today; do
  case "$id" in '' | \#*) continue ;; esac
  [ "$MODE" = today ] || grep -qw -- "$phase" <<<"$PHASES" || continue
  log="$OUT/$id.log"
  [ -f "$log" ] || continue # no fixture: reported above
  why=$(judge "$id" "$expect" "$today" "$log")
  if [ -n "$why" ] && [ "$GROUP" -gt 1 ]; then
    "$YO" check "$CORPUS/$id.yo" --std-path ./std > "$log" 2>&1 < /dev/null
    echo "rc=$?" >> "$log"
    why=$(judge "$id" "$expect" "$today" "$log")
  fi
  if [ -n "$why" ]; then problem "$why"; else pass=$((pass + 1)); fi
done < <(grep -v '^#' "$MANIFEST")

echo "origins corpus ($MODE): $pass passed, $fail failed$([ "$GROUP" -le 1 ] || echo " (QUICK: shared processes, this is no gate)")"
[ $fail -eq 0 ]
