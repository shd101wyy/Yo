# A place is written through a shared reference that an element holds

**Severity:** S1 — safe code writes a place that is borrowed with `&`, and a binding that is not `mut`.

**Status:** FIXED in v0.2.99. Since v0.2.96 or earlier. Found 2027-01-01.

## Reproducer

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
set :: (fn(x : &mut i32) -> unit)({
  x.* = i32(8);
});
main :: (fn() -> unit)({
  c := i32(7);
  s := &c;
  mut(l) := ArrayList(&(i32, c)).new();
  l.push(&c);
  set(&mut l(usize(0)).*);
  println(`${s.*}`);
});
export(main);
```

It printed `8`. `&mut h.r.*` with a field `r : &i32` was E0908.

## Root cause

`reject_write_through_shared_reference_field` walks the place that is written and asks at each step whether it is a reference FIELD, which has a record of its own. A `&` reference that anything else holds has no such record, and the walk went past its `.*`.

Any `.*` of a `&T` on the path of a written place is E0908 now, whatever holds the reference, and so is a call in it that gives a `&` place. The walk ends its question at a raw pointer and at the handle of a `ref` object, which lead to another place.

| The `&` reference is | Before | Now |
| --- | --- | --- |
| a field, a tuple part, a parameter, a local, a payload of `match(o)` or `match(&o)`, an item of a `for`, `get`, `first`, behind a `&` of its holder | E0908 or E0920 | the same |
| an element `l(i)`, `l.index(i)`, `l.index_mut(i)`, an element of an element, of a list that is not `mut`, of a list behind a `&mut` | accepted | E0908 |
| an element that is the receiver of a `self : &mut Self` method | accepted | E0908 |
| the payload of a `Box`, or of a `match(&mut o)`, an item of `get_mut` | accepted | E0908 |
| the inner one of a `&mut &T` | accepted | E0908 |
| the outer one of a `& &mut T` that a call gives: `give(&r).*.*`, `l.index(i).*.*` with `&mut` elements | accepted; E0908 for `get` and `first` | E0908 |
| a field, in the result of a function that returns `&mut T` (`&mut x.r.*`) | accepted | E0908 |
| what a `Rc` holds | E0919 | the same |

Each was tried as a `&mut` argument, a store, a store into a field, the receiver of a `&mut self` method and a `&mut` match, where the form can be written.

Tests: `tests/origins/unsound/shared-reference-*.yo`.
