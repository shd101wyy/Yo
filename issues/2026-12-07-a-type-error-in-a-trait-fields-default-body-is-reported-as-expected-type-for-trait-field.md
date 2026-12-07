# A type error in a trait field's default body is reported as "Expected type for trait field"

**Severity:** S3 — a trait field whose default body does not type-check (`f : (fn(self : Self) -> i32)(true)`) is reported as the uncoded `Expected type for trait field, got (fn(self : Self) -> i32)(true)`, pointing at the field's type; the real error (`E0604: Function body has type bool, but the declared result type is i32`) never appears, and the same body in a plain function reports it.

**Found:** 2026-12-07, lane v85-gcm1c, with the stage-1 binaries of `001e9ae2d` and `a57aff7f8` (seed v0.2.84); the seed behaves the same. **Status:** OPEN.

## Reproducer

`issues/repros/trait-field-default-body-type-error.yo`:

```bash
yo check issues/repros/trait-field-default-body-type-error.yo --std-path ./std
```

```text
error: Expected type for trait field, got (fn(self : Self) -> i32)(true)
  --> issues/repros/trait-field-default-body-type-error.yo:9:33
  |
9 | T :: trait(f : (fn(self : Self) -> i32)(true));
  |                                 ^^
yo: error: check: 1 file(s) failed evaluator coverage
```

With the trait removed, the plain function on the next line reports what is wrong:

```text
error[E0604]: Function body has type `bool`, but the declared result type is `i32`.
```

## Root cause

A trait field's expression is evaluated raw with the propagating `exn`
(`src/evaluator/types/trait.yo`, phase 4 of the trait evaluation), and its value must be a type. The
expression here is a function type applied to a body, `(fn(self : Self) -> i32)(true)`: because the
signature mentions `Self`, the body runs through the definition-time trial, which swallows the `E0604`
and leaves no type value. Phase 4 then reports "not a type" instead of the swallowed error. The
re-raise a plain `::` function gets (`generic_trial_independent_error`: a mismatch between two concrete
types is never swallowed) does not run on this path.

The same message appears for a default body that calls a member the trial cannot resolve
(`twice : (fn(self : &Self) -> Self)(self.abs())` with `abs : (fn(self : &Self) -> Self)`): the reported
expression is the whole field, so nothing says which call failed.

## Fix direction

When phase 4's value is not a type and the trial swallowed an error, re-raise that error (the
`generic_trial_independent_error` channel) rather than "Expected type for trait field"; keep the
current message for an expression that is simply not a type.
