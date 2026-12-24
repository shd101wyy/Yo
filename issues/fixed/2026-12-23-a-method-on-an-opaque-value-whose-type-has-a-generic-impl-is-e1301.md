# A method on an `Impl(Trait)` value is E1301 when the trait's impl for its concrete type is generic

**Severity:** S1 — an internal compiler error on valid input. `yo check` accepts it. A `for` over the value works.

**Fixed:** 2026-12-24, v0.2.94.

**Found:** 2026-12-16 by the lane `v0290/g4`, as a note in `issues/fixed/2026-12-10-an-impl-iterator-parameter-given-a-functions-impl-iterator-result-fails-to-transpile.md`; split from it 2026-12-23. In v0.2.92 and on develop.

## Reproducer

```yo
{ ArrayList } :: import("std/collections/array-list");
{ println } :: import("std/fmt");
own :: (fn(xs : ArrayList(i32)) -> Impl(Iterator(Item := i32)))(xs.into_iter());
main :: (fn() -> unit)({
  mut(a) := ArrayList(i32).new();
  a.push(i32(1));
  mut(it) := own(a);
  println(it.next().unwrap_or(i32(0)));
});
export(main);
```

```text
error[E1301]: internal compiler error: Failed to transpile part of main's body — the emitted C for "__yo_user_main" contains an untranspiled expression, so the program would run without it
```

Expected: `1`. The same inside a function that takes the value as `&mut Impl(Iterator(Item := i32))` or as `generic(I : Type)`. It works when the function returns a `gen`, or a type whose impl of the trait is not generic.

## Also a blanket impl beside the type's own member

```yo
{ println } :: import("std/fmt");
Num :: trait(get : (fn(self : &Self) -> i32));
Mark :: trait(mark : (fn(self : &Self) -> i32));
C :: struct(n : i32);
impl(C, get : (fn(self : &Self) -> i32)(self.n + i32(1000)));
impl(C, Mark(mark : (fn(self : &Self) -> i32)(self.n)));
impl(generic(T : Type), T, where(T <: Mark), Num(get : (fn(self : &Self) -> i32)(self.mark())));
mk :: (fn() -> Impl(Num))(C(n : i32(1)));
main :: (fn() -> unit)({
  c := mk();
  println(c.get());
});
export(main);
```

Expected: `1`, `Num`'s `get` from the blanket impl. v0.2.92 compiles it and prints `1001`: it ran `C`'s own `get`. Since [the lookup keeps to the bound's traits](2026-12-23-a-method-on-an-opaque-value-runs-the-types-first-member-of-that-name.md), `C`'s own member is no candidate, so this program ends in the same E1301. Without `C`'s own `get` it was E1301 on v0.2.92 too. The program is valid, so the fix is the lookup of generic impls, not a diagnostic.

## Root cause

The receiver's method is found through the trait's declaration, which has no body. The call then looks for the concrete type's method (`src/evaluator/calls/function.yo`, the comment "Impl(SomeT)-receiver method call") with `get_type_trait_methods_by_name`, by the type's id. That registry holds the impls written for one type. `ArrayListIntoIter(T)` implements `Iterator` by `impl(generic(T : Type), …)`, which is in the generic-impl registry, so nothing is found, no callee is recorded, and codegen has nothing to call. With a value found there, the call would still need its specialization for `T := i32`.

## Fix

`_opaque_receiver_member` (`src/evaluator/calls/function.yo`) reads the generic impls when the hidden type's own registry has no member of the bound's traits, with the same filter: only those traits and their supertraits. The member of a generic impl needs a specialization for the call, so the call is evaluated once more against it, as an index call through a generic `Index` impl is (`specialize_method_for_call`, `src/evaluator/calls/index-trait.yo`). That evaluation only makes the function: the receiver is not evaluated again, and a local the call moved is not moved twice.

## Test

`tests/opaque-generic-impl.test.yo`.
