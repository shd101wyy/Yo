# A per-step clause's form rules run only where `yo verify` evaluates the predicate

**Severity:** S2 — outside `yo verify`, a malformed `accepts`, `yields` or `completes` clause on a coroutine compiles and is checked with a different meaning. `yields(c, v => (v >= i64(0)))` binds one name where a coroutine's `yields` binds two, so the splice takes `v` for the resume's argument and checks the argument at each `yield`, not the value yielded. The Q2 read rules (VERDICTS-118: a `&mut` or owned argument read outside `old(...)`, an `old(...)` of the argument in `accepts`) are skipped the same way.

## Reproducer

A coroutine `-> (c : Impl(Coroutine(i64)(Yield := i64, Return := unit)))` with `ensures(yields(c, v => (v >= i64(0))))` and a caller, `yo check` and `yo compile --skip-c-compiler` with the stage 1 of `679ef41da`: no diagnostic, rc 0. `yo verify` on the same text (`tests/generators/spec/coro-clause-wrong-binders.yo`) reports the designed E0948:

```text
error[E0948]: This `yields` closure binds 1 name; on a coroutine it binds 2.
```

## Root cause

The form rules lived in `evaluate_yields` (`src/evaluator/builtins/gen.yo`), which runs only when the clause is evaluated as an expression. A function's clauses are evaluated at definition only for a verify target (`src/evaluator/calls/function-type.yo`, the diagnostic evaluation pass); in every other mode the clauses reach `splice_yields_checks`, which rewrites them into asserts without those rules.

## Fix

The rules need only the result's type, not an evaluation, so they are one function, `_step_clause_form`: the result's kind, the closure's binders (shape, count, a name bound twice) and the Q2 reads. `splice_yields_checks` runs it on every clause it checks, in every mode, from the result's evaluated type; `evaluate_yields` runs the same function before it types the binders.

## Tests

`tests/coroutines.test.yo`, "a per-step clause no check reaches, or that reads what it may not, is E0948 (CV-1a)": its cases run under `yo test` (not a verify target), so the binder-count, owned-argument, `&mut`-argument and `old`-in-`accepts` cases fail before the fix and pass after.
