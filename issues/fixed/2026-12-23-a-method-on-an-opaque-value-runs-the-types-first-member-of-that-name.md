# A method on a value returned as `Impl(Trait)` runs the concrete type's first member of that name, not the trait's

**Severity:** S1: wrong code. A valid program compiles without a message and calls another function than the one the source names. v0.2.92 is affected.

**Fixed:** 2026-12-24, v0.2.94.

Found 2026-12-23 by lane call-ref-reads, reading the lookup behind [the E1301 on an `Impl(Iterator)` argument](2026-12-23-next-on-a-mut-impl-iterator-parameter-is-e1301.md).

## Reproducer

```yo
{ println } :: import("std/fmt");
Num :: trait(get : (fn(self : &Self) -> i32));
C :: struct(n : i32);
impl(C, get : (fn(self : &Self) -> i32)(self.n + i32(1000)));
impl(C, Num(get : (fn(self : &Self) -> i32)(self.n)));
mk :: (fn() -> Impl(Num))(C(n : i32(1)));
main :: (fn() -> unit)({
  c := mk();
  println(c.get());
});
export(main);
```

v0.2.92 prints `1001`. Expected: `1`, the member of `Num`, which is all that `Impl(Num)` says about the value.

Which member ran was the order of the `impl`s:

| the type has | v0.2.92 | expected |
| --- | --- | --- |
| its own `get` before the trait's | the type's own | the trait's |
| its own `get` after the trait's | the trait's | the trait's |
| `Alt.get` before `Num.get`, bound `Num` | `Alt.get` | `Num.get` |
| `Alt.get` after `Num.get`, bound `Num` | `Num.get` | `Num.get` |
| a trait default, and its own member of that name before it | the type's own | the default |

Three neighbours:

- A supertrait's member. `Der` has `where(Self <: Base)`. On a value returned as `Impl(Der)`, `c.base()` was E0610. In the body of a `generic(T)` function with `where(T <: Der)`, and of one with a parameter `x : &Impl(Der)`, `x.base()` ran the type's own `base` when it had one: wrong code as well.
- An operator. `a == b` with `a` returned as `Impl(Eq(C))` was E1301.
- A parameterized bound at another type parameter. In the body of a `generic(T, U)` function with `where(T <: Get(U))`, `x.get()` ran the type's own `get`, with no opaque value: 1001 for 1. `where(T <: Get(i32))` was right.

A member that no bound names was and is E0610.

## Root cause

The lookup on an opaque receiver finds the trait's declaration, which has no body, so `src/evaluator/calls/function.yo` looks the concrete type up afterwards to tell codegen which function to call. It took the first member of that name in the concrete type's table and dropped the trait the first lookup had found. The bounded generic body had the same defect once and records the traits at the call site (`_record_bound_method_site`); this path was not included.

The supertrait: the lookup on a type parameter (`get_receiver_methods_of_bounds_from_env`, `src/env.yo`) collected the traits its bounds name, never their supertraits. The body's check found no candidate, so nothing was recorded at the call site and the specialization fell back to the lookup over everything the concrete type has.

The parameterized bound: each evaluation of `Get(U)` mints a trait with an id of its own, so the bound's id is not that of the type's `impl(C, Get(i32)(…))`. The recorded traits matched none of the type's entries, and the specialization fell back to the lookup over everything the type has.

The operator: the second lookup existed for `.` calls only.

## Fix

`_opaque_receiver_member` is the second lookup, for method calls and operators. It keeps the candidates of the traits that supplied the chosen declaration, with the filter the specialization of a generic body uses (`methods_of_traits`). The lookup on a type parameter goes on to the supertraits of a trait that does not declare the member. Where none of the type's entries has the id of a trait the bound names, both lookups take the entries of an instance of the same constructor (`_trait_ids_of_entries`); between several instances the member's type decides.

With supertraits visible, a generic body's check goes further than it did: `self.* != T(0)` under `where(T <: Integer)` is E0634 for its `T(0)`, as `T(0)` is anywhere else in such a body. The check never reached the operand, because `!=` is `Eq`'s and was not found.

Two bounds that both declare the member chose one without a message, as in a generic body, until v0.2.96 made both E0616: `issues/fixed/2026-11-25-two-bounds-declaring-the-same-method-pick-one-silently.md`.

## Test

`tests/opaque-impl-member.test.yo`.
