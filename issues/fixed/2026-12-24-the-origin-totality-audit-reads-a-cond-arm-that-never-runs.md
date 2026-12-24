# The origin totality audit reads a `cond` arm that never runs

**Severity:** S3: a false finding of an audit. No program is affected: an arm that never runs yields nothing.

Found 2026-12-24 by the gate of `VERDICTS-127` rule R: `tests/impl-ref.test.yo` is audited, and its new rows are the first there to clone a list of references. v0.2.92 reports the same.

## Reproducer

```yo
{ ArrayList } :: import("std/collections/array-list");
Foo :: struct(n : i32);
main :: (fn() -> unit)({
  a := Foo(n : i32(1));
  mut(xs) := ArrayList(&Foo).with_capacity(usize(2));
  xs.push(&a);
});
export(main);
```

`YO_AUDIT_ORIGIN_TOTALITY=1 yo check` prints

```text
[origin-totality] untyped origin_of …/std/collections/array-list.yo:256:41 (Self._zst_anchor)()
```

## Root cause

`ArrayList.with_capacity` has the arm `(size_of(T) == usize(0)) => Self._zst_anchor()`. At a sized `T` the condition is `false` at compile time, and `cond` does not evaluate that arm (`src/evaluator/exprs/cond.yo`). `_origin_of_into` (`src/evaluator/utils.yo`, R-ARM) read every arm, so it reached a node with no type. Only a result that carries an origin is read, which is why `T` has to hold a reference.

## Fix

R-ARM leaves out an arm whose condition is `false` at compile time (`_cond_arm_is_dead`). Test: `scripts/check-origin-sinks.sh --totality`, which audits `tests/impl-ref.test.yo`.
