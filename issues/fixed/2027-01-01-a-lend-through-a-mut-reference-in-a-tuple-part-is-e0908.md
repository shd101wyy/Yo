# A lend through a `&mut` reference in a tuple part is E0908

**Severity:** S2 — a correct program is rejected, and the message names a `match` or a `for` that the program does not have.

**Status:** fixed (v0.2.100). v0.2.98 refuses it too. Found 2027-01-01 by the forms of [a write through a shared reference](2027-01-01-a-place-is-written-through-a-shared-reference-that-an-element-holds.md).

## Reproducer

```yo
{ println } :: import("std/fmt");
Bag :: struct(n : i32);
set :: (fn(x : &mut Bag) -> unit)({
  x.n = i32(8);
});
main :: (fn() -> unit)({
  mut(c) := Bag(n : i32(7));
  t := (&mut c, i32(1));
  set(&mut t.0.*);
  println(`${c.n}`);
});
export(main);
```

```
error[E0908]: Cannot pass `t.0` as the `&mut` parameter `x`: `t` is a `match` or `for` binding, which borrows its value, and holds data (Bag) that its owner still holds. The callee writes it, and the write would land in the borrowed copy alone.
```

Accepted: the store `t.0.*.n = i32(8)`, the same lend with `t := &mut c` (`set(&mut t.*)`), and the same program with an `i32` for `Bag`. So `t.0.*.n = …` is the way around it.

## Where

The message is made in `src/evaluator/exprs/assignment.yo`, after `_borrowed_root_walk` has given `t` as the borrowed root of the place. The walk should end at the `&mut` reference in `t.0`, whose referent the write reaches.

## Fix

`_borrowed_root_walk` asks first whether a step of the place reads the `&mut` reference that a field or a tuple part holds (`_goes_through_mut_reference_field`, `src/evaluator/exprs/assignment.yo`); such a write lands in what the reference refers to, never in a copy. Tests: `tests/origins/accepted/a-lend-through-a-mut-reference-in-a-tuple-part.yo`, and `tests/origins/unsound/mut-reference-in-a-tuple-part-*.yo` for the lends that stay refused.
