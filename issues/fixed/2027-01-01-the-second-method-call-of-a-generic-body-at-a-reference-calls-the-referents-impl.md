# The second method call of a generic body at a reference calls the referent's impl

**Severity:** S1 — a program compiles and prints a wrong value.

**Status:** FIXED in v0.2.99. Found 2027-01-01; v0.2.97 and v0.2.98 have it.

## Reproducer

```yo
{ println } :: import("std/fmt");
W :: trait(w : (fn(self : &Self) -> usize));
Bag :: struct(n : usize);
impl(Bag, W(w : (_self -> usize(1))));
impl(generic(T : Type), &T, W(w : (_self -> usize(2))));
s2 :: (fn(generic(T : Type), b : T, where(T <: W)) -> usize)({
  x := b.w();
  y := b.w();
  (x * usize(10)) + y
});
main :: (fn() -> unit)({
  g := Bag(n : usize(0));
  r := &g;
  println(`${s2(r)}`);
});
export(main);
```

It printed `21`: the first call ran the impl of `&Bag`, every later one the impl of `Bag`. `(T <: W).w(&b)` was right, and so was a trait whose method takes `self : Self`.

## Root cause

The body is checked once with `T` abstract, and that check records which type parameter types each receiver. An instance reads the record to call `F`'s own method at `F = &U` (VERDICTS-122 rule 5).

For `b.w()` with `b : T` two members were in reach: `T`'s own, which its bound supplies, and the one that the blanket `impl` gives a `&T`, one probe step later. A bound's member has no value, so the selection could not try it and took the only one that it could try, the blanket's. The call of that one failed ("Cannot unify type variable `T` with type `&T`"), the failure was dropped as a failure of a trial is, and the check of the body ended there. No later receiver had a record, and no later error of the body was reported either: `y := b.nope()` was accepted in a function that nobody calls.

A bound's member now answers before a member of a later probe step (`_bound_member_comes_before`), which is the rule for every other pair (VERDICTS-25 Q2 §1).

Test: `tests/reference-type-arguments-nested.test.yo`, the tests "every call of a generic body …".
