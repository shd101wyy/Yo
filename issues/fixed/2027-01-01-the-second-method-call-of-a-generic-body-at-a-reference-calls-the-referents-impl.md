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

The first `b.w()` ended that check. A receiver that is itself a reference fills a `self : &Self` slot as it is, and the call asked for it by comparing the receiver's type with the slot. A type parameter's `T : W` passes for any type that implements `W`, and with an `impl` of `W` for every `&Q` the slot `&Self` does, so `b` passed for a reference. The call then judged `T` against `&T` and failed ("Cannot unify type variable `T` with type `&T`"). A failure in the check of a generic body is kept for the calls to resolve, so nothing reported it, no later receiver had a record, and no later error of the body was reported either: `y := b.nope()` was accepted in a function that nobody calls.

A value of a type parameter is no longer taken for a reference value there (`try_to_call_function_with_arguments`, `p_slot_value`), so the check comes to its end.

The check of a body can still end early for another reason, for example at a `for` over an `I <: Iterator(Item := i32)`. A receiver after that point is typed by the definition instead: a parameter by the type it is declared with, any other receiver by the type parameter that is bound to its type (`_unchecked_receiver_of`).

Test: `tests/reference-type-arguments-nested.test.yo`, the tests "every call of a generic body …".
