# A `clone()` on a reference VALUE of type `& &U` keeps both references

**Severity:** S2: `ppp.*.clone()` with `ppp : & & &Foo` has type `& &Foo` where VERDICTS-122 rule 3 says `&Foo`. A program that annotates `&Foo` is refused (E0601), and one that annotates `& &Foo` is accepted.

**Status:** FIXED in v0.2.99.

- Filed: 2026-12-18, found by the `v0292/v122q2` lane (VERDICTS-122 Q2) on the tree-built stage 1 of `origin/integ/v0291` (`4674428bd1`). The lane's head behaves the same.
- Rule: `plans/verdicts/VERDICTS-122.md` §2. `clone` takes one reference off. `x.clone()` with `x : &U` is `U`'s `clone`. At `U = &Foo` that is the copy of the `&Foo`, so the result has type `&Foo`.

## Reproducer

`tmp/fixme.yo`:

```yo
Foo :: struct(n : i32);
derive(Foo, Clone);
main :: (fn() -> unit)({
  a := Foo(n : i32(1));
  c := &a;
  pp := &c;
  ppp := &pp;
  (k : i32) = ppp.*.clone();
});
export(main);
```

`yo check tmp/fixme.yo` reports the type it gives:

```text
error[E0601]: Incompatible types:
- Expected: i32
- Given   : &&Foo
  --> vv7.yo:8:4
  |
8 |   (k : i32) = ppp.*.clone();
  |    ^
```

Expected: `Given : &Foo`.

A binding receiver is right. `pp.clone()` with `pp : & &Foo` is a `&Foo` (`tests/ref-of-ref.test.yo`, "clone takes one reference off"). A function cannot return a `& &T` ("This result is a reference to a reference"), so a written deref of a `& & &U` place is the shape that reaches this.

## Root cause

R-PROBE (`_find_receiver_method_of`, `src/evaluator/calls/function.yo`) finds no `clone` on `&Foo`, since no impl names a reference. The miss path treats a shared-reference VALUE whose referent is itself a reference as cloning itself (`_clone_copies_the_reference`, the `& &U` clause). `_try_structural_copy_clone` then lowers the call to the receiver as written, typed as the receiver (`& &Foo`).

The correct lowering reads through once (`ppp.*.*`, a place of type `&Foo`) and copies that. The deref step cannot get there today. Its synthesized `x.*` receiver has no own reference type (`_receiver_own_reference_type` returns `.None` for it), so the retry reads it as another reference VALUE and goes one level further, to `Foo`'s `clone`. Making the synthesized deref a place for the probe changes the R-PROBE ranks of every deref-step call, so it is a fix of its own.

## Test to land with the fix

In `tests/ref-of-ref.test.yo`, next to "clone takes one reference off": `(q : &_RrOne) = ppp.*.clone();` with `ppp := &pp`.

## Fixed

`_try_structural_copy_clone` reads through a receiver that is a value of type `& &U` once and copies that (`_clone_reads_through_the_value`). A name or a field reads through its own reference before that, and a type parameter `F` at `F = & &U` clones `F`: which of the two references was read is asked of the parameter's own type. The same question repaired `x.v.clone()` with `x.v : T` at `T := &U` (E1301), and the clones of an `Option`, a tuple and a list over `& &U` (E0601).

Test: `tests/reference-type-arguments-nested.test.yo`, "clone takes one reference off, and a type parameter's clone none".
