#!/usr/bin/env bash
# Every place that records a lowering has a row in the head comment of
# src/evaluator/yir-build/lowered.yo (plans/backlog/LOAN_FACTS_PASS.md §4.2):
# the twin, for records, of scripts/check-yir-kinds.sh, which covers heads.
#
# A place is a top-level function of src/ that calls `record_lowering` or
# `expr_info_set_lowered_to`, or one that calls a function whose row says
# `(wrapper)`. A row is `//! <file> <function> <kind>`. The kind is a variant
# of `RecordKind`, `(wrapper)`, or `(<file>.yo)`: the family file that lowers
# what the record stands for.
#
# It fails on a place with no row, a row whose place is gone, a row twice, a
# kind that is no variant, and a variant with no row.
#
# A grep gate, no binary needed. Usage: bash scripts/check-yir-records.sh

set -uo pipefail
cd "$(git rev-parse --show-toplevel)" || exit 2

LOWERED=src/evaluator/yir-build/lowered.yo
files=()
while IFS= read -r f; do files+=("$f"); done < <(git ls-files --cached --others --exclude-standard 'src/*.yo' | LC_ALL=C sort)

awk -v lowered="$LOWERED" '
  function problem(msg) { print "  FAIL " msg; bad++ }

  FNR == 1 { fn = "(module level)"; in_table = 0; in_enum = 0 }

  # The table and the kinds.
  pass == 1 && /^\/\/! ```text$/ { in_table = 1; next }
  pass == 1 && /^\/\/! ```$/ { in_table = 0; next }
  pass == 1 && in_table {
    if (NF != 4) { problem(lowered ":" FNR ": a row this script cannot read"); next }
    key = $2 " " $3
    if (key in row) problem(lowered ":" FNR ": " key " has a row at line " row[key] " too")
    row[key] = FNR
    kind[key] = $4
    rows++
    if ($4 == "(wrapper)") wrapper[$3] = $2
    next
  }
  pass == 1 && /^RecordKind :: enum\(/ { in_enum = 1; next }
  pass == 1 && in_enum && /^\);/ { in_enum = 0; next }
  pass == 1 && in_enum && /^  [A-Z][A-Za-z0-9]*,?$/ { v = $1; sub(/,$/, "", v); variant[v] = 1; variants++ }
  pass == 1 { next }

  # The places.
  /^[A-Za-z_][A-Za-z0-9_]* ::/ { fn = $1 }
  {
    line = $0
    sub(/^[[:space:]]+/, "", line)
    if (line ~ /^\/\//) next
    if (line ~ /^(record_lowering|expr_info_set_lowered_to) ::/) next
    hit = (line ~ /(^|[^A-Za-z0-9_])(record_lowering|expr_info_set_lowered_to)\(/)
    for (w in wrapper) if (fn != w && index(line, w "(") && line ~ ("(^|[^A-Za-z0-9_])" w "\\(")) hit = 1
    if (!hit) next
    key = FILENAME " " fn
    if (!(key in place)) { place[key] = FNR; places++ }
  }

  END {
    if (rows == 0 || variants == 0 || places == 0) problem("read " rows + 0 " rows, " variants + 0 " kinds and " places + 0 " places: a pattern of this script is stale")
    for (k in place) if (!(k in row)) { split(k, at, " "); problem(at[1] ":" place[k] ": " at[2] " records a lowering and has no row in " lowered) }
    for (k in row) {
      if (!(k in place)) problem(lowered ":" row[k] ": " k " records no lowering")
      name = kind[k]
      if (name == "(wrapper)") continue
      if (name ~ /^\([a-z-]+\.yo\)$/) {
        gsub(/[()]/, "", name)
        path = "src/evaluator/yir-build/" name
        if ((getline text < path) < 0) problem(lowered ":" row[k] ": " path " does not exist")
        close(path)
        continue
      }
      if (!(name in variant)) problem(lowered ":" row[k] ": " name " is no variant of RecordKind")
      named[name] = 1
    }
    for (v in variant) if (!(v in named)) problem("RecordKind." v " has no row in " lowered)
    if (bad) { print "yir records: " bad " problem(s)"; exit 1 }
    print "yir records: " places " places record a lowering, " variants " kinds, each with its rows"
  }
' pass=1 "$LOWERED" pass=2 "${files[@]}"
