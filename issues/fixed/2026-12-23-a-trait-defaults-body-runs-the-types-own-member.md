# A trait default's `self.m()` runs the type's own `m`, not the trait's

**Severity:** S1: wrong code. A valid program compiles without a message and calls another function than the one the source names. v0.2.92 is affected.

**Fixed:** 2026-12-24, v0.2.94.

Found 2026-12-23 by lane call-ref-reads, testing [the member an opaque value runs](2026-12-23-a-method-on-an-opaque-value-runs-the-types-first-member-of-that-name.md). No opaque value is needed.

## Reproducer

```yo
{ println } :: import("std/fmt");
Der :: trait(
  der : (fn(self : &Self) -> i32),
  (dflt : (fn(self : &Self) -> i32)) ?= (self -> (self.der() + i32(100)))
);
C :: struct(n : i32);
impl(C, der : (fn(self : &Self) -> i32)(i32(9002)));
impl(C, Der(der : (fn(self : &Self) -> i32)(i32(8))));
rg :: (fn(generic(T : Type), x : &T, where(T <: Der)) -> i32)(x.dflt());
main :: (fn() -> unit)({
  c := C(n : i32(1));
  println(c.dflt());
  println(rg(&c));
});
export(main);
```

v0.2.92 prints `9102` twice. Expected: `108` twice. In the default's body `self` is known by the trait alone, so `self.der()` is `Der`'s.

Measured on v0.2.92: right (`108`) when the type's own member has another name, when `impl(C, Der(…))` stands before `impl(C, der : …)`, and when the `impl` writes `dflt` out.

## Root cause

A generic body's check, with the type parameter abstract, records at each method call the traits that supplied the member (`_record_bound_method_site`, `src/evaluator/calls/function.yo`), and a specialization takes its candidates from them. The check of a trait default runs while the trait is being built, with `Self` a type variable that has no bound, so the lookup finds nothing. `YO_DEBUG_SWALLOW=1` shows it:

```text
[anon-swallow] error[E0610]: No method "der" on Self: the type has no field or method with that name.
[kept] site=dgc code=E0610
```

Nothing is recorded, and the body made for `C` (`_materialize_default_body`, `src/evaluator/values/impl.yo`) looks `der` up on `C`, where the type's own member stands first.

## Fix

When the trait is complete, each function default is checked once more as the generic function it is, over a type parameter bounded by the trait (`_check_defaults_as_bounded`, `src/evaluator/types/trait.yo`). The calls on `self` are recorded there as in any bounded body.

Giving the first evaluation a bounded `Self` is not enough. That `Self` is the variable the trait's members' signatures are written over, so a call of one on it ends in `Cannot unify type variable "Self" with type "&Self"`, and nothing after the first call is recorded.

## Test

`tests/trait-default-own-member.test.yo`.
