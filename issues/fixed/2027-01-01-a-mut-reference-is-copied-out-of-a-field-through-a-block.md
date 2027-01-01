# A `&mut` reference is copied out of a field through a block

**Severity:** S1 — two live `&mut` borrows reach one place.

**Status:** FIXED in v0.2.99. Since v0.2.98 or earlier. Found 2027-01-01 by the forms of [a reborrow through a field](2027-01-01-a-shared-reborrow-through-a-field-has-the-fields-own-type.md).

## Reproducer

```yo
{ println } :: import("std/fmt");
R :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(r : &mut(i32, p)));
main :: (fn() -> unit)({
  mut(c) := i32(7);
  mut(h) := R(c)(r : &mut c);
  (w : &mut(i32, (c, h))) = { h.r };
  h.r.* = i32(1);
  w.* = i32(2);
  println(`${h.r.*}`);
});
export(main);
```

`yo check` accepted it. `w := h.r` is E0901: the read would move the reference out of its holder. So was `w := { h.r }`, but not where the position says that it takes a `&mut` reference.

## Root cause

Where a position takes a reference, a field's read is the reference that the field holds. For a bare `h.r` in such a position the reference is moved or lent on by the position's own rule. The value of a block, of an arm or of `the(T, e)` had no rule: the position saw a block, and the read in it copied the reference.

It is E0901 now, in `_reject_mut_reference_field_at_a_tail` (`src/evaluator/exprs/dispatch.yo`).

| Form, with `r : &mut i32` | Before | Now |
| --- | --- | --- |
| `(w : &mut i32) = { h.r }`, with a statement before it, and with `o.h.r` | accepted | E0901 |
| `(w : &mut i32) = if(c, h.r, h.r)`, `match(x, 1 => h.r, _ => h.r)` | accepted | E0901 |
| `the(&mut i32, h.r)` | accepted | E0901 |
| a field: `K(w : { h.r })` | accepted | E0901 |
| `w := h.r`, a block, an `if`, a `match` or a tuple under `:=`, an argument `{ h.r }` | E0901 | the same |
| `K(w : h.r)` | a reborrow, E0911 when `h.r` is used while it lives | the same |
| `x.r` as the result of a function that returns `&mut T` | refused, no reference is written | the same |

With `r : &mut(&(i32, p), p)` the block was E0601, and is E0901 too.

## The way out was refused too

The help says to reborrow, `&mut h.r.*`. In a block or an arm with a written type that was E0601, `Given : &mut &mut i32`: the operand of the lend was read with the type of the lend, so `h.r.*` became the reference in `h.r`. `evaluate_chain_lend` reads it with the type of the place.

Tests: `tests/origins/unsound/mut-copied-out-of-a-field-*.yo`, `tests/reference-field-reborrow.test.yo`.
