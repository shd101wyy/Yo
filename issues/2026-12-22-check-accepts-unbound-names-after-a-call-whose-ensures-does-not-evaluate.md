# After a call whose quantified `ensures` does not evaluate, `yo check` accepts every unbound name in the file

**Severity:** S2 — an invalid program passes `yo check`: after one `push` onto an `ArrayList` whose element type has no `Eq`, an unbound name in any later function of the file is typed `unit` instead of being E0401, and `yo compile` stops with an internal compiler error (E1301).

- Filed: 2026-12-22, found by the lane `v0292/arg-exclusive-calls` beside its task.
- Affects: v0.2.91 (run). Status: open, cause traced.

## Reproducer

Outside the compiler's own tree (a file inside it also needs a written spec, which stops it first):

```yo ignore
{ ArrayList } :: import("std/collections/array-list");
Foo :: struct(s : i32);
one :: (fn(l : &mut ArrayList(Foo), f : Foo) -> unit)({
  l.push(f);
});
main :: (fn() -> unit)({
  nosuch(i32(1));
});
export(main);
```

## Observed

`yo check` prints `evaluator OK` and no E0401. `yo compile`:

```text
error[E1301]: internal compiler error: Failed to transpile part of main's body — the emitted C for "__yo_user_main" contains an untranspiled expression, so the program would run without it
```

Each of these reports the expected `error[E0401]: Variable "nosuch" not found.`:

- `main` written before `one`;
- the bad name in `one` itself, after the `push`;
- `ArrayList(i32)`, or any element type with an `Eq`;
- `pop` or `reserve` instead of `push`.

A different error in the later function, such as a wrong result type (E0604), is still reported.

## Root cause

`ArrayList.push` states an `ensures` with `forall(k : usize, … self(k) == value …)`. At a call,
`_callsite_ensures_or_drop` (`src/evaluator/builtins/contracts.yo`) evaluates the clause at the concrete types and drops
it when that fails, here with E0610 because `Foo` has no `==`. `YO_DEBUG_SWALLOW=1` prints
`[callsite-ensures dropped] error[E0610]`.

`_evaluate_quantifier` sets `ctx.is_evaluating_contract_predicate = true` around the body and restores it after a `try`:

```yo ignore
ctx.is_evaluating_contract_predicate = true;
evaluated_body := try(evaluate_expression_raw(&body, &cur_env, ctx));
ctx.is_evaluating_contract_predicate = prev_pred_flag2;
```

The `try` returns before the restore, and the caller restores only `ctx.spec_context` and the frames. The flag stays
set for the rest of the module. Under it `evaluate_identifier_and_operator` types a name with no binding as `unit`, so
that a clause may name its parameters and result.

## Fix

Bind the result, restore, then `try` it, as `src/evaluator/exprs/while.yo` already does for a loop's clauses. The same
set / `try` / restore order is in `_evaluate_quantifier` (twice), `evaluate_implies` and the two clause evaluators of
`contracts.yo`, and in `src/evaluator/builtins/gen.yo` for a yield's predicate. Only an error that is caught and
dropped makes the leak visible. The test is the reproducer as a `yo check` cli-case that expects E0401.

The fix can turn names that are accepted today into errors, so check `src/`, `std/` and the language tests with it.
