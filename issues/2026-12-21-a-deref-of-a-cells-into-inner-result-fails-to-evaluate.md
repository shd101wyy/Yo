# A deref of a cell's `into_inner()` result fails to evaluate

**Severity:** S2 — a valid program is rejected with an uncoded internal error. `c.into_inner().*`, where `c` is a cell over a reference (`UnsafeCell(&i32)`, `RefCell(&i32)`), stops `yo check` with "Failed to evaluate". The two-statement form `r := c.into_inner(); r.*` checks clean.

**Found:** 2026-12-21, by lane `v91-k1`: the `tests/unsafe-cell.test.yo` row "a RefCell over a reference builds". The bug is reachable only with K1: before K1 a cell's payload could not hold a reference (E0909 at `RefCell(&i32).new`), which is what v0.2.90 reports for the reproducer.

## Reproducer

`issues/repros/2026-12-21-deref-of-a-cell-into-inner-result-fails-to-evaluate.yo`:

```yo
main :: (fn() -> unit)({
  x := i32(1);
  c := UnsafeCell(&i32).new(&x);
  v := c.into_inner().*;
  _ := v;
});
export(main);
```

```text
error: Failed to evaluate, got ((c.into_inner)().(*))
  --> tests/zzt/m1.yo:5:22
  |
5 |   v := c.into_inner().*;
  |                      ^
```

The same failure occurs with `RefCell(&i32)` in place of `UnsafeCell(&i32)`. A by-value consumer that is not a cell (`_take(w : _W) -> &(i32, w)`, then `_take(w).*`) reports a coded E0912 instead.

## Root cause

Not traced. The deref `.*` of a call result evaluates the call, then reads the reference through its origin. Here the origin is the consumed receiver's type argument (the payload's `&i32`), and the payload sits under an `UnsafeCell`, the position K1 made invariant. One of the deref-site rules (`deref_rule_applies`, `is_reference_deref_site` in `src/evaluator/utils.yo`) returns no value and no error for that shape, and the generic "Failed to evaluate" fallback reports it.

## Test

The reproducer moves into `tests/unsafe-cell.test.yo` with the fix. The test row is written today in the two-statement form, with a comment citing this issue.
