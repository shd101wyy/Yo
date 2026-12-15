#!/usr/bin/env bash
# The corpus of the suspendable body (plans/backlog/GENERATORS.md §9.1, G-0c;
# plans/backlog/COROUTINES.md §8 and §9 row 1, C-0b). Each row of
# tests/generators/corpus.tsv names a Yo program, tests/generators/corpus/<id>.yo,
# spelled in the syntax G-1 and C-1 will land, and the same row encoded in the
# reference checker's toy language (tests/generators/model-corpus.test.yo, which
# the language suite runs).
#
# The programs are plain `.yo` files, never `.test.yo`, so `yo test ./tests`
# never runs them: none can type-check before G-1. This script is their gate.
#
# Manifest columns (tab-separated, `#` lines are comments):
#   id      the row; the program is tests/generators/corpus/<id>.yo
#   rule    the rule the row tests (G1–G14 of GENERATORS.md §2, C1–C16 and §4 of
#           COROUTINES.md §2)
#   kind    neg (rejected once the rules land) | pos (a control)
#   expect  the verdict once the rules land, as the reference checker returns it:
#           ACCEPT, an existing code (E0601 E0602 E0610 E0612 E0613 E0901 E0909
#           E0911 E0912 E0916 E0923 E0934 E0935), or a rule the plans name but G-1
#           and C-1 number: YIELD_PLACEMENT, LIVE_ACROSS_YIELD, BODY_FORM,
#           FRAME_CYCLE, AWAIT_IN_BODY, TRY_ITEM, IMPL_POSITION
#   anchor  where the row comes from: G§9.1, C§8, or `model` (an interaction the
#           reference checker found, recorded in the plans)
#   twin    the verdict of the hand-written state-machine twin,
#           tests/generators/twins/<id>.yo, on today's compiler: `-` (no twin),
#           `run` (compiles and exits 0), `run-<rc>`, `compile-fail`, or
#           `<code>|<text>` where <code> is the first error's code and <text> a
#           fixed string its message starts with
#   today   the verdict of `yo check` on the program with today's compiler:
#           `E0401` (the check stops at the first name G-1 and C-1 add, `gen`,
#           `coro`, `yield`, `Coroutine` or `CoroutineState`: everything before
#           it evaluated); an `E<code>` a landed rule now gives (E0941–E0946
#           for the generator body, or any real code); `ACCEPT` where the
#           program checks clean; or the path of an OPEN issue doc,
#           `issues/<doc>.md`, for a row a known bug stops first. A marked row
#           is reported as KNOWN with its doc, never skipped; once it reaches
#           E0401 the marker is a failure to drop.
#
# Modes:
#   today   (default; the G-0c/C-0b gate) every corpus program parses and is
#           formatted (`yo fmt --check`), `yo check` on it gives its `today`
#           verdict (so an evaluation failure before the new syntax, as
#           issues/fixed/2026-11-28-an-associated-type-binding-to-a-reference-type-is-read-as-a-local-borrow.md
#           was, surfaces), and every twin behaves as its `twin` column says. A
#           twin or a verdict that changes is progress (re-record it) or a
#           regression.
#   target  (the G-1/C-1 gate) every corpus program behaves as its `expect`
#           column says under `yo check`, the plan-named rules by the codes
#           G-1b numbered them (RULE_CODES; a `|` separates the codes one rule
#           may take). A row whose verdict a later PR lands is DEFERRED to it
#           (DEFERRED): it is reported, not failed,
#           and a deferred row that already holds is a failure to drop its entry.
# Both modes first cross-check the manifest against the programs and against the
# model test's `verdict("<id>", …, "<expect>")` calls, and tests/generators/spec.tsv
# against §9.4's contract fixtures in tests/generators/spec/ (`today` also requires
# each fixture to parse and be formatted; G-3 moves them under tests/spec).
#
# Usage (from the repository root):
#   YO=<yo binary> [JOBS=<n>] bash scripts/generators-corpus.sh [today|target]
# `today` runs one `yo fmt --check` and one `yo check` per program (JOBS at a time,
# default 4) and one check (plus a compile and a run when the twin runs) per
# twin. Record `today` with a stage 1 of the tree: an older `yo` differs where
# the tree fixed a bug.

set -uo pipefail

MODE=${1:-today}
YO=${YO:-yo}
ROOT=$PWD
MANIFEST=tests/generators/corpus.tsv
CORPUS=tests/generators/corpus
TWINS=tests/generators/twins
MODEL_TEST=tests/generators/model-corpus.test.yo
[ -f "$MANIFEST" ] && [ -d std ] || { echo "run from the repository root" >&2; exit 2; }
case "$MODE" in today | target) ;; *) echo "mode is today or target, got $MODE" >&2; exit 2 ;; esac

# The codes G-1b assigned to the rules the plans name (GENERATORS.md §2's
# diagnostics). Empty means "any rejection".
declare -A RULE_CODES=([YIELD_PLACEMENT]="E0941" [LIVE_ACROSS_YIELD]="E0942" [BODY_FORM]="E0943" [FRAME_CYCLE]="E0944" [AWAIT_IN_BODY]="E0945" [TRY_ITEM]="E0946" [IMPL_POSITION]="E0631|E0632")
# The rows whose verdict a later PR lands (GENERATORS.md §10 and COROUTINES.md
# §10), by id.
declare -A DEFERRED=(
  [gen-boxed-recursion]="cells that carry origins (N2d): issues/2026-12-12-a-recursive-generator-that-borrows-cannot-be-boxed.md"
  [gen-returns-borrow-of-local]="G7 at a call site: issues/questions/2026-12-10-how-does-a-borrowing-generator-carry-its-origin.md"
  [gen-borrowed-place-written]="G7 at a call site: issues/questions/2026-12-10-how-does-a-borrowing-generator-carry-its-origin.md"
  [gen-borrowing-at-spawn]="G7 at a call site: issues/questions/2026-12-10-how-does-a-borrowing-generator-carry-its-origin.md"
  [gen-borrowing-in-rc]="G7 at a call site: issues/questions/2026-12-10-how-does-a-borrowing-generator-carry-its-origin.md"
  [gen-sub-generator-borrows-local]="G7 at a call site: issues/questions/2026-12-10-how-does-a-borrowing-generator-carry-its-origin.md"
  [gen-box-source-borrowed]="G6: issues/2026-12-10-g6-misses-a-borrow-through-a-box-local-and-a-reborrow-through-a-mut-capture.md"
  [gen-walk-mut-capture-twice]="G6: issues/2026-12-10-g6-misses-a-borrow-through-a-box-local-and-a-reborrow-through-a-mut-capture.md"
  [coro-arg-rebound-by-yield]="P1b-1a: R-ASSIGN for a call leaf (VERDICTS-117)"
  [coro-arg-per-resume-places]="P1b-1a: R-ASSIGN for a call leaf (VERDICTS-117)"
  [coro-item-place-written-while-live]="C7 at a call site: issues/questions/2026-12-10-how-does-a-borrowing-generator-carry-its-origin.md"
  [coro-capture-stored-in-arg-holder]="E0912 for a captured reference: issues/2026-12-13-a-captured-reference-stored-through-a-closure-parameter-is-called-a-local.md"
)
# The `agen-` rows are AG-0b's (ASYNC_GENERATORS.md §8): `gen` with one `Io` parameter is
# AG-1's (v0.3.1), so today's check stops at E0943 (a `gen` body takes no parameter) before
# the rule each row tests. The rows whose verdict a landed rule already gives hold and are
# not listed (`agen-await-in-gen-body`: E0945).
for id in agen-one-io-parameter agen-no-parameter agen-yield-in-body agen-yield-in-async-block \
  agen-yield-in-closure agen-borrow-across-yield agen-borrow-across-await agen-scoped-handle-across-yield \
  agen-two-next-while-live agen-move-between-nexts agen-drop-suspended-owned-local agen-dyn-stream \
  agen-two-at-one-slot agen-await-in-body agen-abort-then-next-traps agen-cold-next-dropped; do
  DEFERRED[$id]="AG-1: the one-Io-parameter form (plans/backlog/ASYNC_GENERATORS.md)"
done
DEFERRED[agen-await-in-coro-body]="C-1: the coro surface (the body is a coro; AG-1 adds the help naming the async form)"
deferral() { echo "${DEFERRED[$1]-}"; }

fail=0
deferred=0
problem() { echo "  FAIL $1"; fail=$((fail + 1)); }

# --- cross-checks -----------------------------------------------------------
ids=$(grep -v '^#' "$MANIFEST" | awk -F'\t' 'NF && $1 != "id" { print $1 }')
for f in "$CORPUS"/*.yo; do
  id=$(basename "$f" .yo)
  grep -qx "$id" <<<"$ids" || problem "$id: program has no manifest row"
done
for f in "$TWINS"/*.yo; do
  id=$(basename "$f" .yo)
  grep -qx "$id" <<<"$ids" || problem "$id: twin has no manifest row"
done
model=$(perl -0777 -ne 'while (/verdict\(\s*"([a-z0-9-]+)",.*?"([A-Za-z0-9_@]+)"\s*\)\s*;/sg) { print "$1\t$2\n" }' "$MODEL_TEST")
while IFS=$'\t' read -r id rule kind expect anchor twin today; do
  [ -z "$id" ] && continue
  case "$id" in \#* | id) continue ;; esac
  [ -f "$CORPUS/$id.yo" ] || problem "$id: no program $CORPUS/$id.yo"
  case "$today" in
    E0401) ;;
    E[0-9]*) ;;
    ACCEPT) ;;
    issues/*.md) [ -f "$today" ] || problem "$id: the today marker names $today, which is not an open issue doc" ;;
    *) problem "$id: today '$today' (E0401, an E-code, ACCEPT, or an open issues/<doc>.md)" ;;
  esac
  got=$(awk -F'\t' -v id="$id" '$1 == id { print $2 }' <<<"$model")
  [ "$got" = "$expect" ] || problem "$id: the model test expects '${got:-nothing}', the manifest '$expect'"
  case "$kind" in neg) [ "$expect" != ACCEPT ] || problem "$id: a neg row expects ACCEPT" ;; pos) [ "$expect" = ACCEPT ] || problem "$id: a pos row expects $expect" ;; *) problem "$id: kind '$kind'" ;; esac
  if [ "$twin" = - ]; then
    [ ! -f "$TWINS/$id.yo" ] || problem "$id: a twin exists but the manifest records none"
  else
    [ -f "$TWINS/$id.yo" ] || problem "$id: the manifest records a twin, $TWINS/$id.yo is missing"
  fi
done < <(grep -v '^#' "$MANIFEST")
mcount=$(grep -c . <<<"$model")
rcount=$(grep -c . <<<"$ids")
[ "$mcount" = "$rcount" ] || problem "the model test has $mcount verdicts, the manifest $rcount rows"

# --- the programs -----------------------------------------------------------
OUT=$(mktemp -d)
trap 'rm -rf "$OUT"' EXIT
pass=0
known=0
# The names G-1 and C-1 add: today's check stops at the first one.
NEW_NAMES='gen|coro|yield|Coroutine|CoroutineState'
if [ "$MODE" = today ]; then
  # Every program's `yo check`, JOBS at a time, before the verdicts are read.
  grep -v '^#' "$MANIFEST" | awk -F'\t' 'NF && $1 != "id" { print $1 }' |
    xargs -P "${JOBS:-4}" -I{} sh -c '"$1" check "$2/{}.yo" --std-path "$3/std" > "$4/{}.check" 2>&1; echo $? > "$4/{}.rc"' _ "$YO" "$CORPUS" "$ROOT" "$OUT"
fi
while IFS=$'\t' read -r id rule kind expect anchor twin today; do
  [ -z "$id" ] && continue
  case "$id" in \#* | id) continue ;; esac
  if [ "$MODE" = today ]; then
    if "$YO" fmt --check "$CORPUS/$id.yo" > "$OUT/$id.fmt" 2>&1; then
      pass=$((pass + 1))
    else
      problem "$id: does not parse or is not formatted: $(head -1 "$OUT/$id.fmt")"
    fi
    # Today's verdict: the check reaches the first name G-1/C-1 add, or a
    # recorded code a rule that has landed gives (E0401 is the pre-landing
    # form; E0941–E0946 and the real codes are what a landed rule prints).
    crc=$(cat "$OUT/$id.rc" 2>/dev/null || echo none)
    cfirst=$(grep -m1 '^error' "$OUT/$id.check")
    ccode=$(grep -m1 -oE '^error\[E[0-9]+\]' "$OUT/$id.check" | sed -E 's/^error\[(E[0-9]+)\]/\1/')
    reached=no
    [ "$crc" != 0 ] && grep -qE "^error\[E0401\]: Variable \"($NEW_NAMES)\" not found" <<<"$cfirst" && reached=yes
    case "$today" in
      E0401)
        if [ "$reached" = yes ]; then pass=$((pass + 1)); else problem "$id: today's check stops before the new syntax (rc=$crc): ${cfirst:-no error}"; fi ;;
      E[0-9]*)
        # A code a landed rule gives: the check's first error must be it.
        if [ "$reached" = yes ]; then
          problem "$id: recorded today=$today, but the check stops at the new syntax (E0401)"
        elif [ "$ccode" = "$today" ]; then
          pass=$((pass + 1))
        else
          problem "$id: recorded today=$today, the check's first error is '${ccode:-none}' (rc=$crc): ${cfirst:-no error}"
        fi ;;
      ACCEPT)
        # A row a landed rule accepts: `yo check` must succeed.
        if [ "$crc" = 0 ]; then pass=$((pass + 1)); else problem "$id: recorded today=ACCEPT, check rc=$crc: ${cfirst:-no error}"; fi ;;
      issues/*.md)
        if [ "$reached" = yes ]; then
          problem "$id: marked with $today, but the check now reaches the new syntax: drop the marker"
        else
          known=$((known + 1))
          echo "  KNOWN $id: $today: ${cfirst:-rc=$crc, no error}"
        fi ;;
    esac
    [ "$twin" = - ] && continue
    log="$OUT/$id.twin"
    "$YO" check "$TWINS/$id.yo" --std-path "$ROOT/std" > "$log" 2>&1
    rc=$?
    case "$twin" in
      run | run-* | compile-fail)
        if [ $rc -ne 0 ]; then
          problem "$id: twin recorded as $twin, check rc=$rc: $(grep -m1 '^error' "$log")"
          continue
        fi
        if ! "$YO" compile "$TWINS/$id.yo" --std-path "$ROOT/std" -o "$OUT/$id.bin" > "$log.c" 2>&1; then
          [ "$twin" = compile-fail ] && { pass=$((pass + 1)); continue; }
          problem "$id: twin recorded as $twin, compile failed"
          continue
        fi
        [ "$twin" = compile-fail ] && { problem "$id: twin recorded as compile-fail, it compiles"; continue; }
        # A run-134 twin aborts on purpose: an inner shell takes bash's "Aborted" report.
        rrc=$(bash -c '"$0" > "$1" 2>&1; echo $?' "$OUT/$id.bin" "$OUT/$id.run" 2>/dev/null)
        want=0
        [ "$twin" = run ] || want=${twin#run-}
        [ "$rrc" = "$want" ] && pass=$((pass + 1)) || problem "$id: twin exits $rrc, recorded $twin"
        ;;
      *)
        code=${twin%%|*}
        text=${twin#*|}
        first=$(grep -m1 -oE '^error(\[E[0-9]+\])?' "$log" | sed -E 's/^error\[?//; s/\]$//')
        if [ $rc -eq 0 ]; then
          problem "$id: twin recorded as rejected ($twin), check accepted it"
        elif [ "$first" != "${code#-}" ]; then
          problem "$id: twin's first error is '${first:-uncoded}', recorded '$code': $(grep -m1 '^error' "$log")"
        elif ! grep -m1 '^error' "$log" | grep -qF -- "$text"; then
          problem "$id: twin's first error no longer says '$text': $(grep -m1 '^error' "$log")"
        else
          pass=$((pass + 1))
        fi
        ;;
    esac
  else
    log="$OUT/$id.log"
    "$YO" check "$CORPUS/$id.yo" --std-path "$ROOT/std" > "$log" 2>&1
    rc=$?
    first=$(grep -m1 -oE '^error(\[E[0-9]+\])?' "$log" | sed -E 's/^error\[?//; s/\]$//')
    holds=no
    why=""
    case "$expect" in
      ACCEPT)
        [ $rc -eq 0 ] && holds=yes || why="expected accepted, check rc=$rc: $(grep -m1 '^error' "$log")" ;;
      E[0-9]*)
        [ $rc -ne 0 ] && [ "$first" = "$expect" ] && holds=yes || why="expected $expect, got rc=$rc first='${first:-none}'" ;;
      *)
        want=${RULE_CODES[$expect]-}
        [ $rc -ne 0 ] && { [ -z "$want" ] || grep -qxE "$want" <<<"$first"; } && holds=yes || why="expected $expect${want:+ ($want)}, got rc=$rc first='${first:-none}'" ;;
    esac
    later=$(deferral "$id")
    if [ -n "$later" ]; then
      if [ "$holds" = yes ]; then
        problem "$id: deferred to $later, but its verdict already holds: drop the deferral"
      else
        deferred=$((deferred + 1))
        echo "  DEFER $id: $later"
      fi
    elif [ "$holds" = yes ]; then
      pass=$((pass + 1))
    else
      problem "$id: $why"
    fi
  fi
done < <(grep -v '^#' "$MANIFEST")

# --- §9.4's contract fixtures (tests/generators/spec.tsv) ---------------------
# G-3 joined them to tests/spec: the proof fixtures are in tests/spec/fixtures (valid
# proves, negative is refuted or outside the subset) and the run-time ones stay here.
SPEC=tests/generators/spec
SPECS="$SPEC tests/spec/fixtures/valid tests/spec/fixtures/negative"
sids=$(grep -v '^#' tests/generators/spec.tsv | awk -F'\t' 'NF && $1 != "fixture" { print $1 }')
for f in "$SPEC"/*.yo; do
  grep -qx "$(basename "$f" .yo)" <<<"$sids" || problem "$(basename "$f" .yo): fixture has no row in spec.tsv"
done
for id in $sids; do
  fx=""
  for d in $SPECS; do [ -f "$d/$id.yo" ] && fx="$d/$id.yo"; done
  if [ -z "$fx" ]; then
    problem "$id: no fixture $id.yo in $SPECS"
  elif [ "$MODE" = today ]; then
    if "$YO" fmt --check "$fx" > "$OUT/spec-$id.fmt" 2>&1; then pass=$((pass + 1)); else problem "$id: fixture does not parse or is not formatted: $(head -1 "$OUT/spec-$id.fmt")"; fi
  fi
done

note=""
[ "$known" -gt 0 ] && note=", $known known (each names its open issue doc)"
[ "$deferred" -gt 0 ] && note="$note, $deferred deferred (each names the PR that lands it)"
echo "generators corpus ($MODE): $pass passed, $fail failed$note"
[ $fail -eq 0 ]
