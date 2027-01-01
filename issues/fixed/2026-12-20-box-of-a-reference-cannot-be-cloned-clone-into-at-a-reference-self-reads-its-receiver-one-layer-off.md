# `Box(&T).clone()` is E0601: `CloneInto.clone_into` at `Self := &U` reads its receiver one layer off

**Severity:** S2 — a valid program is rejected: a box over a reference (open since B1, decision
`REFERENCES_AND_ORIGINS.N2d-box`) cannot be cloned, and neither can any generic call of
`(T <: CloneInto).clone_into(x, dst)` at a reference type.

**Status:** FIXED in v0.2.99.

Found 2026-12-20 by lane `v91-cells-b1` on its stage 1 (`17b27527f0`); the generic form reproduces
on the R0 stage 1 (`bin-r0e`, before B1), so it is not B1's.

## Reproducer

```yo
pragma(Pragma.AllowUnsafe);
_dup :: (fn(generic(T : Type), x : &T, where(T <: CloneInto)) -> T)({
  mut(slot) := x.*;
  unsafe((T <: CloneInto).clone_into(x, unsafe.cast(addr_of(slot), *T)));
  slot
});
main :: (fn() -> unit)({
  v := i32(3);
  r := &v;
  c := _dup(&r);
  _ := c;
  ()
});
export(main);
```

```text
error[E0601]: Cannot unify incompatible types:
Expected: "&i32"
Given: "&&i32"
   --> tmp/b1/ci1.yo:4:38
   |
 4 |   unsafe((T <: CloneInto).clone_into(x, unsafe.cast(addr_of(slot), *T)));
   |                                      ^
```

Through `Box`: `b := Box.new(&x); c := b.clone();` reports the same error, raised inside the
prelude's `Box.clone` at `unsafe((T <: CloneInto).clone_into(src_ref, dst))`
(`std/prelude.yo`, `impl(..., where(T <: CloneInto), Box(T), Clone(...))`).

## Root cause

Not yet traced. `clone_into : (fn(self : &Self, dst : *Self) -> unit)` called qualified,
`(T <: CloneInto).clone_into(x, ...)`, with `T := &i32`: the `self : &Self` slot should take the
`&&i32` argument `x`, but the call expects `&i32`. The same shape over `Clone`,
`(T <: Clone).clone(x)` with `clone(self : &Self)`, checks, so the `dst : *Self` parameter or the
blanket `impl(generic(T), where(T <: Clone), T, CloneInto(...))` at a reference `T` is the
suspect.

## The fix asked for

The test that pins it: the reproducer above as a `tests/` program, and
`b := Box.new(&x); c := b.clone();` reading both boxes (accept, ASan clean).

## Fixed

`x` at `x : &T`, `T := &i32` is `& &i32`, which is what `self : &Self` takes. The call saw a slot over a reference and lent `x` itself there, one reference too many. Both call paths ask `argument_of_reference_slot` (`src/evaluator/calls/helper.yo`) now: a name keeps its own type at such a slot, and any other operand is evaluated for the slot's type. A generic function that passes on its reference parameter had the same fault.

Test: `tests/reference-type-arguments-nested.test.yo`, "a Box of a reference and its clone".
