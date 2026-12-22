# After a call whose quantified `ensures` does not evaluate, `yo check` accepts every unbound name in the file

**Severity:** S2 — an invalid program passes `yo check`: after one `push` onto an `ArrayList` whose element type has no `Eq`, an unbound name in any later function of the file is typed `unit` instead of being E0401, and `yo compile` stops with an internal compiler error (E1301).

- Filed: 2026-12-22, found by the lane `v0292/arg-exclusive-calls` beside its task.
- Affects: v0.2.91 (run). Status: fixed. The symptom below was fixed by #2623 (v0.2.92), which deleted the flag; the same
  leak in five sibling places, and the test for all of them, by the branch `v0293/ensures-flag-restore` (v0.2.93).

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

#2623 (a clause reads only the names in its scope) deleted `is_evaluating_contract_predicate`: a clause now binds its
names in a frame, and an unbound one is E0401, also at a call. That fixed the reproducer. No test pinned it.

Two other fields of `EvalContext` were still set, evaluated with `try`, and restored after it, in five places of
`src/evaluator/builtins/contracts.yo`. An error inside one of these forms that is caught (`comptime_expect_error`) left
the field set for the code after it:

| Form | Field | What the later code showed |
| --- | --- | --- |
| `ghost(name := e)` | `spec_context`, `ghost_binding_call` | a run-time call of a contracted function was E0928 |
| `logic(...)`, `lemma(...)` | `spec_context`, and the entry of `g_erased_fn_bodies_in_definition` | the same; after a `lemma`, a bare `lem(x)` in run-time code was accepted |
| the proof block of a `law` | `spec_context` | a run-time call of a contracted function was E0928 |
| the signature of a `law` | `is_law_clause` | a `lemma` whose `ensures` calls a contracted function was accepted |
| the clauses of a `law` that is verified | `is_law_clause` | the same |

Each now binds the result, restores, and then uses `try`. The clause evaluators for `requires`, `ensures`, `invariant`,
`decreases` and `assert` already did.

Tests: `tests/cli-cases/check-valid-code-after-a-caught-clause-error-is-accepted` and
`tests/cli-cases/check-invalid-code-after-a-caught-clause-error-is-rejected`, one file per form and the reproducer above.
