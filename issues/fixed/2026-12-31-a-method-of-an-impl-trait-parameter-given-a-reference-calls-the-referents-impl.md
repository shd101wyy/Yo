# A method of an `Impl(Tr)` parameter given a reference calls the referent's impl

**Severity:** S1 — a program compiles and prints a wrong value: `v : Impl(W)` and `v : T` with `T <: W` call two different impls for one argument.

**Status:** FIXED in v0.2.99. Found 2026-12-31 with a compiler of e298e7ce56 (Linux x86_64, clang).

## Reproducer

```yo
{ println } :: import("std/fmt");
W :: trait(weight : (fn(self : &Self) -> usize));
Bag :: struct(n : usize);
impl(Bag, W(weight : (fn(self : &Self) -> usize)(self.n)));
impl(generic(T : Type), where(T <: W), &T, W(weight : (fn(self : &Self) -> usize)(self.*.*.weight() + usize(10))));
by_impl :: (fn(v : Impl(W)) -> usize)(v.weight());
by_name :: (fn(generic(T : Type), v : T, where(T <: W)) -> usize)(v.weight());
main :: (fn() -> unit)({
  b := Bag(n : usize(3));
  r := &b;
  println(`${by_impl(r)} ${by_name(r)}`);
});
export(main);
```

It printed `3 13`. Both calls are given a `&Bag`, whose `weight` is 13. At two references the C did not compile.

## Root cause

The body's check records which type parameter types a receiver (`g_type_parameter_receivers`), so that an instance takes the methods of what the parameter is there and does not read through it (VERDICTS-122 rule 5). The variable of `Impl(W)` has no name in scope, so it was not recorded, and the instance ranked the receiver as it ranks a `&Bag` anywhere: `Bag`'s own method first. It is recorded too now. Its slot is a by-value one at a reference, as a named parameter's is, in the signature of an instance whose body is still being evaluated as well (`_is_opaque_slot_of_reference`).

A string literal had the same fault in a direct call. `v : T` solves `T` to `&(str, static)`, and `v : Impl(W)` bound the variable itself, which read as `str`: with an `impl` of `W` for `str` and one for `&T`, `by_impl("one")` called the first and `by_name("one")` the second. `v : &Impl(W)` given a literal did not compile. The hidden type is now the one that a named parameter solves to (`_literal_at_opaque_slot`).

Test: `tests/reference-type-arguments-nested.test.yo`, "an Impl(Tr) parameter does what a type parameter does", "Impl(Tr) at a static reference" and "Impl(Tr) given a string literal".
