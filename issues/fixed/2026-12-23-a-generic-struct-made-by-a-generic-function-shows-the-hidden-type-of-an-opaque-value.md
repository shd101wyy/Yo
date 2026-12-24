# A generic struct returned by a generic function shows the hidden type of an `Impl(Trait)` value in its field

**Severity:** S1: wrong code. `h.v.get()` runs the concrete type's own `get`, not the member of the trait that the value's type names. The checker also accepts members that `Impl(Num)` does not have. v0.2.92 is affected.

**Fixed:** 2026-12-24, v0.2.94.

Found 2026-12-23 by lane call-ref-reads, testing [the member an opaque value runs](2026-12-23-a-method-on-an-opaque-value-runs-the-types-first-member-of-that-name.md).

## Reproducer

```yo
{ println } :: import("std/fmt");
Num :: trait(get : (fn(self : &Self) -> i32));
C :: struct(n : i32);
impl(C, get : (fn(self : &Self) -> i32)(self.n + i32(1000)), only : (fn(self : &Self) -> i32)(i32(77)));
impl(C, Num(get : (fn(self : &Self) -> i32)(self.n)));
H :: (fn(comptime(T) : Type) -> comptime(Type))(struct(v : T));
hold :: (fn(generic(T : Type), v : T) -> H(T))(H(T)(v : v));
mk :: (fn() -> Impl(Num))(C(n : i32(1)));
main :: (fn() -> unit)({
  h := hold(mk());
  println(h.v.get());
  println(h.v.only());
});
export(main);
```

v0.2.92 accepts it and prints `1001` and `77`. Expected: `1` for the first, and E0610 for the second, as for `mk().only()`. An unknown member's message names the hidden type: `No method "nope" on C`.

## What keeps the opaque type

Measured with the compiler of `v0293/train-b` (`0a4f352cb6`):

| the value goes through | its type afterwards |
| --- | --- |
| `id :: (fn(generic(T : Type), x : T) -> T)(x)` (v0.2.92) | `Impl(Num)` |
| a function that returns `Option(T)`, or a generic enum of one's own | `Impl(Num)` |
| a tuple `(mk(), i32(2))` | runs the trait's member |
| a function that returns a generic struct `H(T)` | `C` |

## Root cause

A call binds `T` to the hidden type `C`, so the substituted result of `hold` is `H(C)`. When the declared result is a struct with type arguments and the substituted one has no type variable left, the call evaluates the result's expression again (`rre_era_suspect`, `_evaluate_funcval_runtime_call`, `src/evaluator/calls/function.yo`), and that gives `H(Impl(Num))`. The result was dropped for having a type variable: a rule meant for closures, whose `Impl(Fn(…))` wrapper all calls share.

## Fix

A result whose type variables are all opaque value types (`is_opaque_value_type`, which no closure is) is adopted.

What a method of the generic struct returns, and an element of a list, showed the hidden type until [the next fix](2026-12-24-a-method-of-a-generic-type-returns-the-hidden-type-of-an-opaque-value.md).

## Test

`tests/opaque-generic-struct.test.yo`.
