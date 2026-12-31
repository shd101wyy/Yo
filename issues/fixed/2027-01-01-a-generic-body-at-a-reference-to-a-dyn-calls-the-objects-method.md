# A generic body at a reference to a `Dyn` calls the object's method

**Severity:** S1 — a program compiles and prints a wrong value.

**Status:** FIXED in v0.2.99. Found 2027-01-01, while testing the forms of [the second method call](2027-01-01-the-second-method-call-of-a-generic-body-at-a-reference-calls-the-referents-impl.md).

## Reproducer

```yo
{ println } :: import("std/fmt");
Bag :: struct(n : usize);
D :: trait(d : (fn(self : &Self) -> usize));
impl(Bag, D(d : (_self -> usize(1))));
impl(generic(Q : ?Sized), &Q, D(d : (_self -> usize(2))));
g :: (fn(generic(T : Type), b : T, where(T <: D)) -> usize)(b.d());
h :: (fn(generic(T : Type), b : T, where(T <: D)) -> usize)((T <: D).d(&b));
main :: (fn() -> unit)({
  a := Bag(n : usize(0));
  (e : &Dyn(D)) = dyn(&a);
  println(`${g(e)} ${h(e)}`);
});
export(main);
```

It printed `1 2`. Both are calls of `T`'s own `d`, and `T` is `&Dyn(D)`, whose impl is the one for every `&Q` (VERDICTS-122 rule 5): `2 2`.

## Root cause

The evaluator resolved `b.d()` to the method of `&Dyn(D)`. The lowering to YIR read only the receiver's type: any receiver that reaches a `Dyn` through references, with a member of the object's name, was a call through its vtable (`_try_dyn_member`).

A call that the evaluator resolved to a method of a reference type is no call through a vtable now (`_is_member_of_a_reference`). `e.d()` outside a generic body is still the object's method: there the evaluator had recorded the reference's method too, because the object's has no value to try, and only the lowering's reading of the type gave the right call. The selection itself takes the object's member now (`_declared_member_comes_before`).

Test: `tests/reference-type-arguments-nested.test.yo`, the test "a generic body at a reference to a Dyn".
