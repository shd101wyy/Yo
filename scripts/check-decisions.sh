#!/usr/bin/env bash
# Checks plans/DECISIONS.tsv, the registry of binding decisions
# (plans/backlog/AGENT_ONLY_POSITION.md §3.2, DC-1 and DC-3).
#
# The registry is one tab-separated row per decision, under this header row:
#
#   id  status  tags  rule  anchor  check
#
#   id      PLAN.local-id (`REMOVE_MACROS.D7`, `VALUES_AND_OWNERSHIP.36`,
#           `AGENTS.no-compat-shims`) or a verdict (`VERDICTS-103`). Unique.
#   status  `decided`, `void`, or `superseded-by <id>` naming another row.
#   tags    comma-separated lowercase subjects (`derive,traits`). They are
#           what `scripts/decisions-for.sh <tag>` matches.
#   rule    the rule in one line.
#   anchor  the file that holds the decision, then optionally where in it
#           (`plans/reference/REMOVE_MACROS.md §7 D7`). The file must exist.
#   check   for a `decided` row: what enforces it, as comma-separated items,
#           each a diagnostic code (`E0011`, defined in src/diagnostics.yo and
#           explained in src/diagnostics-registry.yo) or a repository path (a
#           test file, a cli-case directory, a script); or `none: <reason>`.
#           For a `void` or `superseded-by` row: `-`.
#
# The `none` ratchet: the number of `decided` rows whose check is `none: …`
# must equal the count in plans/DECISIONS.none-baseline. A change that adds a
# `none` row raises the baseline in the same change; one that gives a row a
# check lowers it.
#
# DC-3: a plan (outside plans/archive/) or an issues/questions/ doc that
# proposes a change may carry a line `Touches: <id>, <id>` (bold or not,
# outside code fences). Each named id must be a row, and not a void one.
#
# Exit 1 on any finding, 0 otherwise. Pure bash and awk; seconds.
#
#   bash scripts/check-decisions.sh
#   DECISIONS_TSV=/tmp/copy.tsv DECISIONS_BASELINE=/tmp/base bash scripts/check-decisions.sh
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1

TSV="${DECISIONS_TSV:-plans/DECISIONS.tsv}"
BASELINE="${DECISIONS_BASELINE:-plans/DECISIONS.none-baseline}"
HEADER=$'id\tstatus\ttags\trule\tanchor\tcheck'
fail=0

err() {
  printf '%s\n' "$*"
  fail=1
}

if [ ! -f "$TSV" ]; then
  echo "check-decisions: no registry at $TSV"
  exit 1
fi
if [ "$(head -1 "$TSV")" != "$HEADER" ]; then
  err "$TSV:1: the header row must be exactly: id, status, tags, rule, anchor, check (tab-separated)"
fi

# Codes the diagnostics registry explains: E-codes defined in
# src/diagnostics.yo whose constant src/diagnostics-registry.yo names past its
# import list (so at least twice).
known_codes=" "
while IFS=' ' read -r name code; do
  if [ "$(grep -cw -- "$name" src/diagnostics-registry.yo)" -ge 2 ]; then
    known_codes="$known_codes$code "
  fi
done < <(sed -nE 's/^(E_[A-Z0-9_]+) :: "(E[0-9]{4})";.*/\1 \2/p' src/diagnostics.yo)

# Pass 1: shape, ids, statuses, tags. Pass 2 needs every id first.
declare -A status_of=()
declare -A line_of=()
lineno=1
none_count=0
rows=0
while IFS= read -r line || [ -n "$line" ]; do
  lineno=$((lineno + 1))
  [ -z "$line" ] && { err "$TSV:$lineno: empty line"; continue; }
  IFS=$'\t' read -r -a f <<< "$line"
  tabs="${line//[^$'\t']/}"
  if [ "${#tabs}" -ne 5 ]; then
    err "$TSV:$lineno: ${#tabs} tabs, want 5 (six columns: id, status, tags, rule, anchor, check)"
    continue
  fi
  id="${f[0]}" status="${f[1]}" tags="${f[2]}" rule="${f[3]:-}" anchor="${f[4]:-}" check="${f[5]:-}"
  rows=$((rows + 1))
  for col in "$id" "$status" "$tags" "$rule" "$anchor" "$check"; do
    [ -n "$col" ] || { err "$TSV:$lineno: an empty column"; continue 2; }
  done
  if ! [[ "$id" =~ ^[A-Z][A-Z0-9_]*(-[0-9]+)?(\.[A-Za-z0-9][A-Za-z0-9-]*)?$ ]]; then
    err "$TSV:$lineno: id \"$id\" is not PLAN.local-id or VERDICTS-N"
  fi
  if [ -n "${line_of[$id]:-}" ]; then
    err "$TSV:$lineno: id $id repeats line ${line_of[$id]}"
  fi
  line_of[$id]=$lineno
  status_of[$id]="$status"
  case "$status" in
    decided | void) ;;
    "superseded-by "*) ;;
    *) err "$TSV:$lineno: $id: status \"$status\" is not decided, void or superseded-by <id>" ;;
  esac
  IFS=',' read -r -a tag_list <<< "$tags"
  for t in "${tag_list[@]}"; do
    [[ "$t" =~ ^[a-z0-9][a-z0-9-]*$ ]] || err "$TSV:$lineno: $id: tag \"$t\" is not lowercase-hyphenated (comma-separated, no spaces)"
  done
done < <(tail -n +2 "$TSV")

# Pass 2: superseded-by targets, anchors, checks.
lineno=1
while IFS= read -r line || [ -n "$line" ]; do
  lineno=$((lineno + 1))
  tabs="${line//[^$'\t']/}"
  [ "${#tabs}" -eq 5 ] || continue
  IFS=$'\t' read -r id status _tags _rule anchor check <<< "$line"
  [ -n "$check" ] || continue
  if [[ "$status" == "superseded-by "* ]]; then
    target="${status#superseded-by }"
    if [ "$target" = "$id" ]; then
      err "$TSV:$lineno: $id is superseded by itself"
    elif [ -z "${status_of[$target]:-}" ]; then
      err "$TSV:$lineno: $id is superseded by $target, which is not a row"
    fi
  fi
  anchor_file="${anchor%% *}"
  [ -f "$anchor_file" ] || err "$TSV:$lineno: $id: anchor file $anchor_file does not exist"
  if [ "$status" != "decided" ]; then
    [ "$check" = "-" ] || err "$TSV:$lineno: $id is $status, so its check is \"-\", not \"$check\""
    continue
  fi
  if [[ "$check" == none:* ]]; then
    reason="${check#none:}"
    [[ "$reason" =~ [^[:space:]] ]] || err "$TSV:$lineno: $id: \"none:\" needs a reason"
    none_count=$((none_count + 1))
    continue
  fi
  [ "$check" != "-" ] || { err "$TSV:$lineno: $id is decided, so its check is an enforcing item or \"none: <reason>\", not \"-\""; continue; }
  IFS=',' read -r -a items <<< "$check"
  for item in "${items[@]}"; do
    item="${item#"${item%%[![:space:]]*}"}"
    item="${item%"${item##*[![:space:]]}"}"
    if [[ "$item" =~ ^E[0-9]{4}$ ]]; then
      [[ "$known_codes" == *" $item "* ]] || err "$TSV:$lineno: $id: $item is not a code in src/diagnostics.yo explained by src/diagnostics-registry.yo"
    elif [ -z "$item" ]; then
      err "$TSV:$lineno: $id: an empty item in the check column"
    elif [ ! -e "$item" ]; then
      err "$TSV:$lineno: $id: check path $item does not exist"
    fi
  done
done < <(tail -n +2 "$TSV")

# The none ratchet.
if [ ! -f "$BASELINE" ]; then
  err "check-decisions: no baseline at $BASELINE"
else
  want=$(grep -v '^[[:space:]]*#' "$BASELINE" | grep -m1 -E '^[0-9]+$' || true)
  if [ -z "$want" ]; then
    err "$BASELINE: no count line (one line holding the number of decided rows whose check is none)"
  elif [ "$none_count" -gt "$want" ]; then
    err "NONE GREW: $none_count decided rows have check \"none: …\", the baseline is $want. Give the new row a check, or raise $BASELINE to $none_count in this change and say why in the PR"
  elif [ "$none_count" -lt "$want" ]; then
    err "NONE SHRANK: $none_count decided rows have check \"none: …\", the baseline is $want. Lower $BASELINE to $none_count in this change so the ratchet holds"
  fi
fi

# DC-3: `Touches:` lines name rows that exist and are not void.
touch_files=()
while IFS= read -r -d '' f; do touch_files+=("$f"); done < <(
  find plans -path plans/archive -prune -o -name '*.md' -type f -print0 2>/dev/null
  find issues/questions -name '*.md' -type f -print0 2>/dev/null
)
touches=0
if [ "${#touch_files[@]}" -gt 0 ]; then
  while IFS=$'\t' read -r where ids; do
    touches=$((touches + 1))
    ids="${ids//\`/}"
    IFS=', ' read -r -a named <<< "$ids"
    [ "${#named[@]}" -gt 0 ] || err "$where: a Touches: line names no id"
    for n in "${named[@]}"; do
      n="${n%.}"
      [ -n "$n" ] || continue
      if [ -z "${status_of[$n]:-}" ]; then
        err "$where: Touches: $n is not a row of $TSV"
      elif [ "${status_of[$n]}" = "void" ]; then
        err "$where: Touches: $n is void; name the decision that replaced it"
      fi
    done
  done < <(awk '
    FNR == 1 { fence = 0 }
    /^[[:space:]]*(```|~~~)/ { fence = !fence; next }
    fence { next }
    match($0, /^[[:space:]]*(\*\*)?Touches:(\*\*)?[[:space:]]*/) {
      printf "%s:%d\t%s\n", FILENAME, FNR, substr($0, RLENGTH + 1)
    }' "${touch_files[@]}")
fi

if [ "$fail" = 0 ]; then
  echo "check-decisions: $rows rows, $none_count decided with check none (baseline $want), $touches Touches: lines; all good"
fi
exit $fail
