# `(T <: Clone).clone(x)` at a reference type calls a function that does not exist

**Severity:** S2 — a right program passes `yo check` and its C does not compile.

**Status:** FIXED in v0.2.99. Found 2026-12-31 with a compiler of e298e7ce56 (Linux x86_64, clang).

## Reproducer

```yo
{ String } :: import("std/string");
dup :: (fn(generic(T : Type), x : &T, where(T <: Clone)) -> T)((T <: Clone).clone(x));
main :: (fn() -> unit)({
  s := String.from("one");
  r := &s;
  _c := dup(&r);
});
export(main);
```

clang: use of an undeclared identifier. `x.clone()` compiles.

## Root cause

Every `&U`, `fn` and closure that is `Copy` is `Clone` without an impl. The method call `x.clone()` knows that (`_try_structural_copy_clone`), the member named through the bound did not, and codegen was left with a member that has no function. The call is evaluated as the method call (`_structural_clone_as_method`).

Test: `tests/reference-type-arguments-nested.test.yo`, "clone takes one reference off, and a type parameter's clone none".
