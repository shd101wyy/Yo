# A per-step clause whose closure head is a call, or binds one name twice, is not E0948

**Severity:** S3 — `yields(c, f(a, v) => P)` and `yields(c, { n }(a, v) => P)` are accepted in silence (the call head and the capture list are dropped), and `yields(c, (x, x) => P)` reports an unrelated E0401 for a name the user never wrote as a binder.

## Reproducer

A coroutine `-> (c : Impl(Coroutine(i64)(Yield := i64, Return := unit)))` with the clause written three ways, `yo check` with the stage 1 of `af3b55683`:

```text
== yields(c, f(a, v) => (v >= i64(0)))         (no diagnostic, rc 0)
== yields(c, { n }(a, v) => (v >= i64(0)))     (no diagnostic, rc 0)
== yields(c, (x, x) => (v >= i64(0)))
error[E0401]: Variable "v" not found.
  --> b.yo:1:39
```

## Root cause

`_clause_binders` (`src/evaluator/builtins/gen.yo`) took the arguments of any call on the left of `=>` as the binders, without checking that the call is the `(a, v)` group (`tuple(a, v)` after the parse), and `evaluate_yields` checked only how many binders there are, not that they differ.

## Fix

`_clause_binders` accepts a call head only when it is `tuple(...)`, so the other shapes get E0948's "binds plain names" message, and `evaluate_yields` rejects a name bound twice with E0948 ("This `yields` closure binds `v` twice."). A `_` binder may repeat: it names nothing.

## Tests

`tests/coroutines.test.yo`, "a per-step clause no check reaches, or that reads what it may not, is E0948 (CV-1a)": a `f(a, v)` head and a `(v, v)` head, each expected to be E0948.
