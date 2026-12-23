#!/usr/bin/env bash
# Every builtin call head has one row in the lowering's table
# (plans/backlog/LOAN_FACTS_PASS.md §4, src/evaluator/yir-build/kinds.yo).
#
# The heads are the `BK_*` and `BF_*` constants of src/expr.yo and the heads
# `_evaluate_expression` (src/evaluator/exprs/dispatch.yo) names by a string
# literal. The rows are the `_row(&mut t, HEAD, …)` lines of kinds.yo. It fails
# on a head with no row, a row with no head, a head with two rows, and two
# constants with one spelling (one of their rows would be lost).
#
# A grep gate, no binary needed. Usage: bash scripts/check-yir-kinds.sh

set -uo pipefail
cd "$(git rev-parse --show-toplevel)" || exit 2

awk '
  function problem(msg) { print "  FAIL " msg; bad++ }
  FNR == 1 { file++ }

  # src/expr.yo: BF_LAW :: "law";
  file == 1 && /^B[KF]_[A-Za-z0-9_]* ::/ {
    name = $1
    if (!match($0, /"[^"]*"/)) { problem("src/expr.yo:" FNR ": " name " is not a string literal"); next }
    text = substr($0, RSTART, RLENGTH)
    if (text in spelled) problem(name " and " spelled[text] " are both " text)
    spelled[text] = name
    head[name] = "src/expr.yo:" FNR
    constants++
  }

  # src/evaluator/exprs/dispatch.yo: ast_expr_is_fn_call_of(expr, "->", …)
  file == 2 && /^[A-Za-z_][A-Za-z0-9_]* ::/ { inside = ($1 == "_evaluate_expression") }
  file == 2 && inside && !/^[[:space:]]*\/\// {
    line = $0
    while (match(line, /ast_expr_is_fn_call_of\(expr, "[^"]*"/)) {
      text = substr(line, RSTART, RLENGTH)
      sub(/^[^"]*/, "", text)
      if (!(text in spelled)) { head[text] = "src/evaluator/exprs/dispatch.yo:" FNR; literals++ }
      line = substr(line, RSTART + RLENGTH)
    }
  }

  # src/evaluator/yir-build/kinds.yo: _row(&mut t, BF_LAW, …);
  file == 3 && /^[[:space:]]*_row\(/ {
    if (!match($0, /_row\(&mut t, ("[^"]*"|B[KF]_[A-Za-z0-9_]*), /)) {
      problem("kinds.yo:" FNR ": a row this script cannot read")
      next
    }
    name = substr($0, RSTART + 13, RLENGTH - 15)
    if (name in row) problem("kinds.yo:" FNR ": " name " has a row at line " row[name] " too")
    row[name] = FNR
    rows++
  }

  END {
    if (constants == 0 || literals == 0 || rows == 0) problem("read " constants + 0 " constants, " literals + 0 " literal heads and " rows + 0 " rows: a pattern of this script is stale")
    for (h in head) if (!(h in row)) problem(head[h] ": " h " has no row in src/evaluator/yir-build/kinds.yo")
    for (h in row) if (!(h in head)) problem("kinds.yo:" row[h] ": " h " is no head of src/expr.yo or of the dispatch")
    if (bad) { print "yir kinds: " bad " problem(s)"; exit 1 }
    print "yir kinds: " constants " constants and " literals " literal heads, each with one row"
  }
' src/expr.yo src/evaluator/exprs/dispatch.yo src/evaluator/yir-build/kinds.yo
