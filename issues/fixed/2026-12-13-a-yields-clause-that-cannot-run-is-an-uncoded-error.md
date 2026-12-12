# A `yields` clause that cannot run is an uncoded error at `yo compile`

**Severity:** S3 — the program is rightly rejected, but by an uncoded internal message ("ghost-only builtin") that points at the user's clause and names no rule.

## Symptom

VERDICTS-118 probe `c4` (v0.2.89 C-1 build):

```yo ignore
evens :: (fn(n : i32, ensures(yields(g, v => forall((k : i32) => ((k < i32(0)) || (v >= i32(0))))))) -> (g : Impl(Iterator(Item := i32))))(gen(…));
```

`yo compile` fails with an uncoded "ghost-only builtin" error at the clause. The same predicate in an ordinary `ensures` compiles: there it is proof-only and not asserted (`c4b`).

## Root cause

`splice_yields_checks` built an assert from every clause and never asked `ensures_is_runtime_checkable`. The assert put `forall` into run-time code, where its evaluator rejects it outside a ghost context.

## Fix

A per-step clause whose predicate cannot run is E0948 until its proof exists (G15b for `yields`, CV-1b for the coroutine forms): "cannot run as a check (it quantifies, or calls a `logic` function), and nothing proves it yet". The splice asks `ensures_is_runtime_checkable` of the predicate. After the proofs, DEFAULT_ON_VERIFICATION D14 decides: such a clause is proved, or the build fails.

## Tests

- `tests/generators.test.yo`, "a yields clause no check reaches, or that cannot run, is E0948".
- `tests/coroutines.test.yo`, "a per-step clause no check reaches, or that reads what it may not, is E0948 (CV-1a)", for the coroutine forms.
