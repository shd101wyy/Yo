# A reference parameter captured by copy is "a local" when stored through the callback's `&mut` parameter

**Severity:** S2 — a valid closure that copies a `&(T, r)` parameter (`{ v }`) and stores it through its own `&mut Option(&(T, r))` parameter is rejected with E0912 ("a reference to the local `v`"); the store is within the declared origin `r`, so nothing escapes.

**Found:** 2026-12-20, by lane `v91-k1` while re-recording the corpus row `store-widen-refcell` (its `RefCell.with_mut` store first met the implicit-capture error, then this E0912; the row now stores with `c.replace(...)`). Reproduces on develop (`11b1ebca35`, the loop-clauses stage 1) without cells.

## Reproducer

```yo
_apply :: (fn(generic(r : Origin), slot : &mut Option(&(i32, r)), f : Impl(FnMut(s : &mut Option(&(i32, r))) -> unit)) -> unit)({
  mut(g) := f;
  g(slot);
});
_store :: (fn(generic(r : Origin), slot : &mut Option(&(i32, r)), v : &(i32, r)) -> unit)(
  _apply(slot, { v }(s) => {
    s.* = .Some(v);
  })
);
main :: (fn() -> unit)({
  x := i32(1);
  mut(slot) := Option(&(i32, x)).None;
  _store(&mut slot, &x);
  _ := slot.is_some();
});
export(main);
```

```text
error[E0912]: Cannot store a reference to the local `v` through `s`: `s`'s pointee belongs to the caller and outlives this call, while the origin names a local of this function, whose storage ends with the body.
  --> tests/origins/zz-cap2.yo:7:11
  |
7 |     s.* = .Some(v);
  |           ^
```

Without the capture list (`s => { s.* = .Some(v); }`) the first error is uncoded and calls the parameter a local borrow:

```text
error: Cannot capture the borrow 'v' in a closure implicitly: 'v' is a local borrow (`v := &place`, `v := &mut place`), a second-class borrow of another place, and an implicit capture would copy the borrow into a closure that may outlive it. Name it in the capture list: `{ v }(...) => ...` copies a `&T` reference (the closure then refers to what `v` refers to), and `{ v : &mut v.* }(...) => ...` reborrows a `&mut T`.
```

Since v0.2.100 (the tree borrow checker is deleted) the loan-facts pass refuses it, as E0923: the capture's origin and the `r` of `s` are two origins to it, and nothing says that the one lives as long as the other, although both are the `r` of `_store`.

## Root cause

Traced by behaviour only. `{ v }` copies the reference, so the capture's value carries `v`'s origin `r`; the store check through the closure's `&mut` parameter instead roots the stored value at the capture binding `v` itself, a local of the closure's frame, and so reports E0912 (the return rule for a store through a parameter's pointee). The implicit-capture message (`src/evaluator/values/anonymous-function.yo`, "Cannot capture the borrow") carries no E-code and describes every reference binding as `v := &place`, a parameter included.

## The same loss as E0923 (2026-12-31)

A closure or an `io.async` block that captures a `v : &(i32, p)` beside `dst : &mut Option(&(i32, p))` and stores `v`
into `dst.*` is refused with E0923, "a value holding origin `v`": the capture keeps the parameter's name as its origin
and not `p`. The same store in the function's own body is accepted.

```yo ignore
(mut(g) : Impl(FnMut() -> unit)) = ({ dst, v }() => {
  dst.* = .Some(v);
});
```
