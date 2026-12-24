# An operator that an `Impl(Trait)` value's bound does not name is an internal error

**Severity:** S3: an invalid program is rejected with an internal compiler error (E1301) instead of the missing operator. v0.2.93 is affected.

**Fixed:** 2026-12-25, v0.2.94.

Found 2026-12-25 by lane opaque-last, writing `tests/opaque-hidden-type-slot.test.yo`.

## Reproducer

```yo
Num :: trait(get : (fn(self : &Self) -> i32));
impl(i32, Num(get : (fn(self : &Self) -> i32)(self.*)));
word :: (fn() -> Impl(Num))(i32(7));
main :: (fn() -> unit)({
  x := (word() + i32(1));
});
export(main);
```

`yo check` accepted it and `yo compile` stopped at E1301. Expected: E0610, no operator `+` with the receiver type `Impl(Num)`.

## Root cause

The operator dispatch (`src/evaluator/calls/function.yo`) reports a missing operator only for a receiver whose type is fully known, and an opaque type counted as a type variable. The call went on with the type `unit` and no function.

## Fix

An opaque value type is a known type there.

## Test

`tests/opaque-hidden-type-slot.test.yo`, "a binding, a field, an element and an assignment".
