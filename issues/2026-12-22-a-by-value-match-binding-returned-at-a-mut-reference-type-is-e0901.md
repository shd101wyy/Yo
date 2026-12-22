# A by-value `match` binding returned at a `&mut` reference type is E0901

**Severity:** S2 — a valid program is rejected: a generic `-> T` that returns a field moved out of `self` by a
`match` destructuring is E0901 at `T := &mut i32`, though the binding owns the moved `&mut` and returning it
moves it. std's `UnsafeCell(T).into_inner()` has this shape, so `UnsafeCell(&mut i32).into_inner()` is E0901 too.

**Found:** 2026-12-22, by lane `v91-fix-k1-origins` (H2), writing the positive row for a `&mut` under an
`UnsafeCell` once K1's wall (`type_holds_mut_ref_under_unsafe_cell`) is removed. The user-generic form reproduces
with the v0.2.90 seed and with H1's stage 1 (develop's evaluator); the cell form needs H2.

## Reproducer

`issues/repros/2026-12-22-a-by-value-match-binding-returned-at-a-mut-reference-type-is-e0901.yo`:

```yo
{ assert } :: import("std/assert");
_B :: (fn(comptime(T) : Type) -> comptime(Type))(struct(_v : T));
impl(
  generic(T : Type),
  _B(T),
  into : (fn(self : Self) -> T)(
    match(self, { _v : v } => v)
  )
);
main :: (fn() -> unit)({
  mut(x) := i32(1);
  b := _B(&mut i32)(_v : &mut x);
  r := b.into();
  r.* = i32(2);
  assert(x == i32(2), "x");
});
export(main);
```

```text
error[E0901]: use of moved value: cannot copy `addr_of((v.(*)))`, whose type `&mut i32` is move-only, and it cannot be moved either: it is borrowed from the value that holds it (an element, or a binding into another value).
   --> auto-generated://value-mut-read:11:31
   |
11 |     match(self, { _v : v } => v)
   |                               ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^
note: in `(b.into)`, instantiated here
```

## Root cause (not yet traced to a line)

The node is `auto-generated://value-mut-read`: R3's value tail (`VALUE_*_READ_PATH`,
`rewrite_value_reference_tails`) reads a reference binding in a by-value `-> T` result position, specialized at
`T := &U`, as the marked `addr_of(name.*)`, the reference value the binding holds. For a `&mut` that read is a
copy of a move-only value; the binding `v` here is not a reference binding into `self` but the owner of the
`&mut` `self` gave up, so the tail should move it, as it does at `T := i32`.

## Fix and test

Leave a by-value `match` binding of a consumed scrutinee out of the value-tail rewrite (it moves). Test: the
reproducer moves to `tests/` as a passing row, and `UnsafeCell(&mut i32).new(&mut x).into_inner()` writes `x`.
