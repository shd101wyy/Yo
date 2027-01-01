# A `&mut` reference is lent through a `&` capture

**Severity:** S1 — two calls of an `Fn` closure can hold the exclusive lend of one place at once.

**Status:** fixed (v0.2.100). Found 2027-01-01 with the deletion of the tree borrow checker; v0.2.98 and v0.2.99 accept the program and print 8.

## Reproducer

```yo
{ println } :: import("std/fmt");
H :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(r : &mut(i32, p)));
set :: (fn(x : &mut i32) -> unit)({
  x.* = i32(8);
});
main :: (fn() -> unit)({
  mut(c) := i32(7);
  h := H(c)(r : &mut c);
  (g : Impl(Fn() -> unit)) = ({ h : &h }() => {
    set(&mut h.r.*);
  });
  g();
  println(`${c}`);
});
export(main);
```

It was accepted and printed 8. Rust refuses it (E0596): the reference in `h.r` is behind a `&`. The store `h.r.* = i32(8)` was refused (E0908).

The same hole: the reference in a tuple part, a second capture of the capture (`{ h : &h.* }`), the capture of a `&` loop's element, a local borrow (`y := &mut h.r.*`), a `&mut self` method and `std/mem`'s `replace`. Not open: an element of a captured list (`xs(0).r`), which `IndexMut` refuses.

## Root cause

`local_borrow_require_writable` judged only a place whose root has a row in the table of local borrows. A `&` capture has none, and the rule of a capture (`reject_write_through_shared_reference_binding`) looks at the binding whose own storage the place is, which ends at the `&mut` reference field.

## Fix

Whether the root is read-only is the property of its slot, so a root without a row is judged too. The same change keeps the refusal for the binding of a `&` match, whose row went with the tree checker.

Tests: `tests/origins/unsound/mut-reference-behind-*.yo`, with the right twins `mut-reference-behind-a-mut-capture-pos.yo` and `mut-reference-behind-a-mut-match-pos.yo`.
