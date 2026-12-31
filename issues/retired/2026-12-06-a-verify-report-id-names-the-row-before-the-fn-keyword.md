# A verify report id names the row before the `fn` keyword

**Severity:** S3: every `yo verify` report line and every synthetic task id (`fn@<module>:<row>`) points one row above the function; a function whose `fn` is on the first row is reported at row `0`.

**Retired (2026-12-31):** `yo verify` no longer exists; the ids of `yo check --report` are 1-based `file:line:col`.

Found 2026-12-06 by lane v85-fixes, while matching reports by id in
`tests/internal/verifier-trait-variance.test.yo`. It reproduces with the published seed v0.2.84
itself, so it is older than both branches of that lane.

## Reproducer

`tmp/fixme.yo` (the `fn` keyword is on row 1):

```yo
share :: (fn(total : i64) -> i64)({
  total
});
pragma(Pragma.Verify);
```

```text
$ yo verify tmp/fixme.yo; echo $?
  ok       fn@tmp/fixme.yo:0 [verify] — no obligations
verify: 1 ok, 0 assumed, 0 outside-subset, 0 unproven, 0 infeasible, 0 contradictory, 0 refuted, 0 solver-error, 0 subset-error (1 of the ok vacuous) — 0 queries, 0 cached, 0 folded, 0 probe queries (0 cached), 0 ms
verify: harness OK
0
```

The reported row is the `fn` keyword's minus one in every spelling probed:

| the `fn` keyword on row                                                     | reported |
| --------------------------------------------------------------------------- | -------- |
| 1 (the reproducer above)                                                    | 0        |
| 2, after `pragma(Pragma.Verify);` on row 1                                  | 1        |
| 3, a blank row before the definition                                        | 2        |
| 4, a comment row inside `share :: (`                                        | 3        |
| 2 and 4 (two functions)                                                     | 1 and 3  |

Every diagnostic points from 1. The same function with a wrong result type gives
`error[E0604]: Function body has type `i64`, but the declared result type is `i32`.` at
`tmp/fixme.yo:1:35` under the same seed.

## Root cause

Not traced to the line. The id is composed where the fn literal is evaluated
(`src/evaluator/calls/function-type.yo`): `report_id` is `<head>@<module>:<row>` with `tok :=
ast_expr_token(expr)`, the token the parser attached to the `fn` literal's node, and `row` is
`tok.*.row` printed as it is. In every spelling probed that token's row is one less than the
`fn` keyword's row, so the defect is in the token the parser attaches to that node (or in the
row the lexer gives the keyword), not in the report printer.

## Test when fixed

A test in `tests/internal` that loads a fixture with two verified functions, one whose `fn` is
on row 1 and one written as `share :: (` with its `fn` two rows below, and asserts that each
report id ends in `:<row>` with the `fn` keyword's row. Today the ids end in `:0` and in one
less than that row.
