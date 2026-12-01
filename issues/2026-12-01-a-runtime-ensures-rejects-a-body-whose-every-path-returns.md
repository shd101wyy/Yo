# A run-time `ensures` rejects a body whose every path returns

**Severity:** S2 — a function with a run-time `ensures` (no pragma, or `verify+`) whose body leaves through `return(...)` on every path does not compile: the evaluator reports `Cannot assign "begin" expression to variable when it contains "return" statement.` at the body, though the same function without the `ensures` compiles. The workaround is to make the last exit a value (`x` rather than `return(x)`).

- Filed: 2026-12-01, by lane `e1v` (ERRORS_AS_VALUES E-1v), while sweeping its `tests/spec` fixtures through `scripts/verify-both-modes.py`: the verify+ copy of a function whose body ends in `return(i32(1))` failed evaluation.
- Status: open. Reproduces with v0.2.81 and with the v0.2.82 release candidate (`a4083b16a`). Not a verifier bug: `yo verify` in `verify` mode proves the function (E-1v), which writes no run-time check.

## Reproducer

`issues/repros/2026-12-01-a-runtime-ensures-rejects-a-body-whose-every-path-returns.yo`:

```yo
sign :: (fn(x : i32, ensures((r == i32(-1)) || (r == i32(1)))) -> (r : i32))({
  if(x < i32(0), {
    return(i32(-1));
  });
  return(i32(1));
});
main :: (fn() -> unit)({
  _ := sign(i32(3));
});
export(main);
```

`yo check` (v0.2.81 and the v0.2.82 candidate):

```text
error: Cannot assign "begin" expression to variable when it contains "return" statement.
  --> tmp/lastret.yo:1:78
  |
1 | sign :: (fn(x : i32, ensures((r == i32(-1)) || (r == i32(1)))) -> (r : i32))({
  |                                                                              ^^^^^
```

The same happens for a `cond` or `match` body whose every arm returns.

## Root cause

`src/evaluator/builtins/contracts.yo`'s `wrap_function_body_with_contracts`
checks the tail by binding the body's value, `(<ret> : T) = (<body>)`, then
asserting the clauses on `<ret>`. A body that never reaches its end has no
value, and `src/evaluator/exprs/assignment.yo`
(`throw_rhs_contains_control_flow_expression_error`) rejects a binding whose
right-hand side always leaves the function. E-0b already checks every
`return` on its own; the tail binding is what is left.

## Fix (proposed)

When the body cannot reach its end (its control flow always returns), the
wrapper emits the body as it is (each `return` is already checked) and binds
no tail value; otherwise it keeps today's binding.

## Test

To land with the fix: the reproducer as a `tests/contracts-every-return.test.yo` row
(compiles and runs, and a wrong `return` still panics with `ensures failed`),
and `tests/spec/fixtures/negative/early-return-violates-ensures.yo`'s `sign`
moved to `tests/spec/fixtures/valid/`, so that the both-modes sweep covers it.
