#!/usr/bin/env bash
# B2's gate of the loans pass (plans/backlog/LOAN_FACTS_PASS.md §8.3): the
# pass's verdict beside the tree checker's, over every program of
#   tests/origins/unsound/          (header `// expect: accept | E0xxx`)
#   tests/origins/corpus.tsv        (column `expect`)
#   tests/generators/corpus.tsv     (the rows of rules G2, G6, G7, C2, C6, C7 and C16)
#   tests/origins/facts/review/     (header as `unsound`; programs the tree
#                                   checker need not reject, so they are no
#                                   part of scripts/origins-unsound.sh)
# Each program is one `yo check` under YO_BORROW_FACTS, one process a program:
# a file's verdict must not depend on the files checked before it. The
# `[loan-facts]` lines of each log go to scripts/yir-facts-compare.py with
# tests/origins/facts/DISAGREEMENTS.tsv; a difference with no row fails, and
# so does a row that explains nothing (tests/origins/facts/README.md).
# QUICK=1 is a quick look while working and no gate: a process checks 100
# programs (scripts/check-programs.sh), and only the programs that a failure
# names are checked again on their own.
#
# Usage (from the repository root):
#   YO=<yo binary> bash scripts/yir-facts-gate.sh [options]
#     --gate b2|b4|none     which kinds of row may be open (default b2)
#     --ablation            run under YO_BORROW_FACTS_ABLATE and print, for each
#                           rule, how many programs need it; fails when one of
#                           $ABLATION_RULES is needed by none
#     --allow-no-verdict    count the bodies the pass did not judge, do not fail
#     --excuse-known        take an N entry marked `+` and a checker entry on a line
#                           no path reaches out of the left-overs, for reading
#                           a first report; no gate runs with it
#                           (tests/origins/facts/README.md)
#     --only <set>          unsound | corpus | generators | review (repeatable)
#     --verbose             print each excused entry
#   JOBS=<n>                processes at once (default 4)
#   QUICK=1                 the quick look
#   SHARD=<i>/<n>           CI: the programs whose index is i modulo n
#   OUT=<dir>               keep the logs and the manifest there
#   KNOBS="A=1 B=2"         the environment of each check (default
#                           "YO_BORROW_FACTS=1 YO_YIR=all")

set -uo pipefail

YO=${YO:-yo}
JOBS=${JOBS:-4}
KNOBS=${KNOBS:-"YO_BORROW_FACTS=1 YO_YIR=all"}
# The rules §8.3 wants a row of the corpus for. R1 and the slot's merge
# (§5.6) are the derivation's and have no switch; `lazy` and `classes` are
# reported with the rest and not required.
ABLATION_RULES=${ABLATION_RULES:-"H1,H2,H3,H4,old-save,C2,N1,N2,N3,N4,rule-3,rule-4,G6"}
[ -d tests/origins/unsound ] && [ -d std ] || { echo "run from the repository root" >&2; exit 2; }

gate=b2
ablation=0
allow=0
excuse=0
verbose=0
sets=()
while [ $# -gt 0 ]; do
  case "$1" in
    --gate) gate=${2:-}; shift 2 ;;
    --ablation) ablation=1; shift ;;
    --allow-no-verdict) allow=1; shift ;;
    --excuse-known) excuse=1; shift ;;
    --only) sets+=("${2:-}"); shift 2 ;;
    --verbose) verbose=1; shift ;;
    *) echo "unknown option $1" >&2; exit 2 ;;
  esac
done
case "$gate" in b2 | b4 | none) ;; *) echo "--gate is b2, b4 or none, got '$gate'" >&2; exit 2 ;; esac
[ ${#sets[@]} -gt 0 ] || sets=(unsound corpus generators review)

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

if [ -n "${OUT:-}" ]; then
  mkdir -p "$OUT"
else
  OUT=$(mktemp -d)
  trap 'rm -rf "$OUT"' EXIT
fi
mkdir -p "$OUT/logs"
units="$OUT/units.tsv" # <id> TAB <expect> TAB <program>
: >"$units"

# What a corpus row expects of the pass: `accept`, a code, or `-` for a rule
# the plan names and has not numbered. A program that is rejected today and
# has to be is expected to have today's code: `expect` was written before the
# codes were, and a code the pass does not own means that it never sees the
# program (`index-mut-twice`: E0927).
expect_of() { # <expect> <today>
  local expect=$1 today=${2%%|*}
  case "$expect:$today" in
    ACCEPT:*) ;;
    *:E[0-9][0-9][0-9][0-9]) echo "$today"; return ;;
  esac
  case "$expect" in
    ACCEPT) echo accept ;;
    */E[0-9][0-9][0-9][0-9]) echo "${expect##*/}" ;;
    E[0-9][0-9][0-9][0-9]) echo "$expect" ;;
    *) case "$today" in accept) echo accept ;; *) echo - ;; esac ;;
  esac
}

for set in "${sets[@]}"; do
  case "$set" in
    unsound)
      while IFS= read -r prog; do
        name=$(basename "$prog" .yo)
        expect=$(sed -n 's|^// expect: *||p' "$prog" | head -1)
        [ -n "$expect" ] || expect=-
        printf 'unsound/%s\t%s\t%s\n' "$name" "$expect" "$prog" >>"$units"
      done < <(find tests/origins/unsound -maxdepth 1 -name '*.yo' | LC_ALL=C sort)
      ;;
    corpus)
      while IFS=$'\t' read -r id _anchor _kind _phase expect today; do
        case "$id" in '' | '#'* | id) continue ;; esac
        printf 'corpus/%s\t%s\t%s\n' "$id" "$(expect_of "$expect" "$today")" "tests/origins/corpus/$id.yo" >>"$units"
      done <tests/origins/corpus.tsv
      ;;
    generators)
      while IFS=$'\t' read -r id rule _kind expect _anchor _twin today; do
        case "$id" in '' | '#'* | id) continue ;; esac
        case "$rule" in G2 | G6 | G7 | C2 | C6 | C7 | C16) ;; *) continue ;; esac
        printf 'generators/%s\t%s\t%s\n' "$id" "$(expect_of "$expect" "$today")" "tests/generators/corpus/$id.yo" >>"$units"
      done <tests/generators/corpus.tsv
      ;;
    review)
      while IFS= read -r prog; do
        name=$(basename "$prog" .yo)
        expect=$(sed -n 's|^// expect: *||p' "$prog" | head -1)
        [ -n "$expect" ] || expect=-
        printf 'review/%s\t%s\t%s\n' "$name" "$expect" "$prog" >>"$units"
      done < <(find tests/origins/facts/review -maxdepth 1 -name '*.yo' | LC_ALL=C sort)
      ;;
    *) echo "--only is unsound, corpus, generators or review, got '$set'" >&2; exit 2 ;;
  esac
done

manifest="$OUT/manifest.tsv" # <id> TAB <expect> TAB <log>
runs="$OUT/runs.tsv"         # <program> TAB <log>
: >"$manifest"
: >"$runs"
idx=0
while IFS=$'\t' read -r id expect prog; do
  if [ $((idx % shard_n)) -eq "$shard_i" ]; then
    log="$OUT/logs/${id//\//__}.log"
    if [ -f "$prog" ]; then
      printf '%s\t%s\t%s\n' "$id" "$expect" "$log" >>"$manifest"
      printf '%s\t%s\n' "$prog" "$log" >>"$runs"
    else
      echo "  FAIL $id: no program $prog"
      missing=1
    fi
  fi
  idx=$((idx + 1))
done <"$units"

[ "$ablation" -eq 1 ] && KNOBS="$KNOBS YO_BORROW_FACTS_ABLATE=1"
export YO
GROUP=1
[ -z "${QUICK:-}" ] || GROUP=100
check_all() { # <programs in a process> <runs.tsv>
  # shellcheck disable=SC2086
  env $KNOBS JOBS="$JOBS" GROUP="$1" bash scripts/check-programs.sh "$2"
}
check_all "$GROUP" "$runs"

args=(--manifest "$manifest" --ledger tests/origins/facts/DISAGREEMENTS.tsv --gate "$gate")
[ "$allow" -eq 1 ] && args+=(--allow-no-verdict)
[ "$excuse" -eq 1 ] && args+=(--excuse-known)
[ "$verbose" -eq 1 ] && args+=(--verbose)
# A shard sees a part of the units: a row of another shard's unit is not
# stale, and a rule that no unit of the shard needs may be needed elsewhere,
# so the rules are required by an unsharded run alone.
if [ "$shard_n" -gt 1 ]; then
  args+=(--partial)
  [ "$ablation" -eq 1 ] && args+=(--ablation)
elif [ "$ablation" -eq 1 ]; then
  args+=(--ablation --require-needed "$ABLATION_RULES")
fi
report="$OUT/report.txt"
python3 -I scripts/yir-facts-compare.py "${args[@]}" >"$report" 2>&1
rc=$?
if [ $rc -ne 0 ] && [ "$GROUP" -gt 1 ]; then
  # The units of the failures: `FAIL <id>: …`, or the row of `FAIL ledger line <n>: …`.
  sed -n 's/^  FAIL ledger line \([0-9]*\): .*/\1/p' "$report" >"$OUT/failed-rows"
  {
    sed -n 's/^  FAIL \([a-z]*\/[^ :]*\): .*/\1/p' "$report"
    awk -F'\t' 'NR == FNR { row[$1] = 1; next } FNR in row { print $1 }' "$OUT/failed-rows" tests/origins/facts/DISAGREEMENTS.tsv
  } | sort -u >"$OUT/failed-units"
  awk -F'\t' 'FILENAME == ARGV[1] { unit[$1] = 1; next }
    FILENAME == ARGV[2] { if ($1 in unit) log_of[$3] = 1; next }
    $2 in log_of' "$OUT/failed-units" "$manifest" "$runs" >"$OUT/again.tsv"
  if [ -s "$OUT/again.tsv" ]; then
    echo "checked again, each on its own: $(cut -f1 "$OUT/again.tsv" | xargs -n1 basename | sed 's/\.yo$//' | head -40 | tr '\n' ' ')"
    check_all 1 "$OUT/again.tsv"
    python3 -I scripts/yir-facts-compare.py "${args[@]}" >"$report" 2>&1
    rc=$?
  fi
fi
cat "$report"
[ "$GROUP" -le 1 ] || echo "QUICK: shared processes, this is no gate"
[ "${missing:-0}" -eq 1 ] && rc=1
exit $rc
