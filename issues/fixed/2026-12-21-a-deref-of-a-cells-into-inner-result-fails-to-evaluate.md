# A deref of a cell's `into_inner()` result fails to evaluate

**Severity:** S2 — a valid program is rejected with an uncoded internal error. `c.into_inner().*`, where `c` is a cell over a reference (`UnsafeCell(&i32)`, `RefCell(&i32)`), stops `yo check` with "Failed to evaluate". The two-statement form `r := c.into_inner(); r.*` checks clean.

**Fixed:** 2026-12-23, v0.2.93, by #2666.

**Found:** 2026-12-21, by lane `v91-k1`: the `tests/unsafe-cell.test.yo` row "a RefCell over a reference builds". The bug is reachable only with K1: before K1 a cell's payload could not hold a reference (E0909 at `RefCell(&i32).new`), which is what v0.2.90 reports for the reproducer.

## Reproducer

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

The `.*` arm for a place whose type is a reference (`_evaluate_property_access_node`, `src/evaluator/exprs/property-access.yo`) took a written `.*` only on a name, a field read or another `.*`. On any other expression that yields a reference, a call such as `o.unwrap()`, no arm applied, the property lookup looked for a field named `*`, and the node was left without an `ExprInfo`. #2666 widened the arm to every operand that is not a projection call.

## Test

`tests/unsafe-cell.test.yo`: "the reference into_inner() returns is read by .* without a binding".
