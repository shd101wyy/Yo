# A struct field typed `Impl(Tr)` with a plain trait passes `check` and is an internal compiler error

**Severity:** S2 — `check` accepts a program that cannot be compiled; it fails closed (E1301).

Found on 2026-12-30 (lane v97-impl-inside-a-type), with v0.2.97's development head.

## Reproducer

`issues/repros/2026-12-30-a-struct-field-typed-with-an-impl-of-a-plain-trait-is-an-internal-compiler-error.yo`:

```yo
{ println } :: import("std/fmt");
Num :: trait(get : (fn(self : &Self) -> i64));
N :: struct(k : i64);
impl(N, Num(get : (fn(self : &Self) -> i64)(self.k)));
S :: struct(v : Impl(Num));
mk :: (fn(k : i64) -> S)(S(v : N(k : k)));
main :: (fn() -> unit)({
  s := mk(i64(3));
  println(&s.v.get());
});
export(main);
```

```text
error[E1301]: internal compiler error: Failed to transpile part of main's body
```

## Root cause

A field has one type, and `Impl(Num)` names none. The same field with `Impl(Future(...))`, `Impl(Iterator(...))` or `Impl(Coroutine(...))` is
E0631 (`src/evaluator/types/struct.yo`), and with `Impl(Fn(...))` an error of `src/evaluator/types/field.yo`. No rule covers the other traits.

## Fix

One rule for every `Impl(...)` in a field, E0631, whose help names `Box(Dyn(Num))` and a type parameter of the struct. `E0644` (an `Impl(...)` inside
the type of a result or a parameter) has the walk that finds one deeper in the field's type, `unknown_impl_types` (`src/types/utils.yo`).

## Fixed (v0.2.98)

`reject_impl_in_a_field` (`src/evaluator/types/function.yo`): E0631 for every `Impl(...)` that a field of a struct, an enum or a union writes, alone, inside another type or through an alias. A type parameter set to such a type (`Holds(type_of(v))`) names one type and stays accepted. Tests: `tests/type-soundness.test.yo`.
