# The help of a moved `Impl(Trait)` value calls it a closure

**Severity:** S3: a misleading diagnostic. The error is right; its help says that the value is a closure and names captures it does not have. v0.2.92 is affected.

Found 2026-12-24 by lane opaque-last, writing `tests/opaque-generic-method.test.yo`.

## Reproducer

```yo
{ println } :: import("std/fmt");
Num :: trait(get : (fn(self : &Self) -> i32));
C :: struct(n : i32);
impl(C, Num(get : (fn(self : &Self) -> i32)(self.n)));
mk :: (fn(n : i32) -> Impl(Num))(C(n : n));
main :: (fn() -> unit)({
  a := mk(i32(1));
  b := a;
  println(b.get());
  println(a.get());
});
export(main);
```

```text
error[E0901]: use of moved value: `a`
help: `a` is a closure, and a closure is `Copy` exactly when every by-value capture is: write `a.clone()` for a copy (it clones each by-value capture), move it once (a by-value parameter `p : T` takes it), or capture by `&` what it only reads.
```

`a.clone()` is E0610: `Num` has no `clone`. A useful help says that `Impl(Num)` is move-only for its callers unless its bound lists `Copy` or `Clone` (`-> Impl(Num, Clone)`), and that a `&T` parameter borrows it.

## Cause

`_is_closure_type` (`src/evaluator/utils.yo`) asks `is_bound_closure_identity`, which is true of every resolved `Impl(...)` wrapper that is no future. `is_opaque_value_type` tells the two apart. The branches after it advise `derive(…, Copy, Clone)`, which is wrong for an opaque type too, so it needs a text of its own.
