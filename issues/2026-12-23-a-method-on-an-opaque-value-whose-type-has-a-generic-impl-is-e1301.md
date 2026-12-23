# A method on an `Impl(Trait)` value is E1301 when the trait's impl for its concrete type is generic

**Severity:** S1 — an internal compiler error on valid input. `yo check` accepts it. A `for` over the value works.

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

## Root cause

The receiver's method is found through the trait's declaration, which has no body. The call then looks for the concrete type's method (`src/evaluator/calls/function.yo`, the comment "Impl(SomeT)-receiver method call") with `get_type_trait_methods_by_name`, by the type's id. That registry holds the impls written for one type. `ArrayListIntoIter(T)` implements `Iterator` by `impl(generic(T : Type), …)`, which is in the generic-impl registry, so nothing is found, no callee is recorded, and codegen has nothing to call. With a value found there, the call would still need its specialization for `T := i32`.
