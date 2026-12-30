# An element of a list declared without `mut` is written

**Severity:** S2. An immutable binding changes, with no diagnostic. The binding owns its elements alone, so no shared borrow sees the write.

- Filed: 2026-12-28 (v0.2.96, lane arm-borrow). The v0.2.95 candidate does the same.
- Component: `src/evaluator/utils.yo`, `place_root_binding`.

## Reproducer

`issues/repros/2026-12-28-an-element-of-a-list-without-mut-is-written.yo`:

```yo
{ ArrayList } :: import("std/collections/array-list");
_list :: (fn() -> ArrayList(i32))({
  mut(l) := ArrayList(i32).new();
  l.push(i32(1));
  l
});
_write :: (fn(p : &mut i32) -> unit)({
  p.* = i32(5);
});
main :: (fn() -> unit)({
  xs := _list();
  xs(usize(0)) = i32(5);
  _write(&mut xs(usize(0)));
});
export(main);
```

`yo check` accepts both writes. `xs.index_mut(usize(0))` and `xs.push(...)` are refused with E0917, and an element of an `Array` is
judged. `plans/reference/VALUES_AND_OWNERSHIP.md` (decision 47) counts an element write as a write of the binding. An arm, a tuple's
element and a constructor's field that lend `&mut xs(usize(0))` accept it in the same way.

## Root cause

`place_root_binding` returns no binding when a step indexes something other than an `Array`: its comment says that a collection is a
handle to storage the binding only points to. That was true of the `ref` collections. `ArrayList` is a value now.

## Fix

Follow a step that `index_mut` serves to its receiver, as `lend_place_reference_type` does. This refuses programs that compile
today, so it needs a sweep of `src/`, `std/` and `tests/`, and a line under `### Breaking changes`.

## Fixed (v0.2.98)

`place_root_binding` follows a step that `index_mut` serves to its receiver, so an element write, a `&mut` lend of an element and a `&mut self` call on one are judged at the binding (E0917), nested lists, a list in a struct or a `Box` and a by-value parameter included. A step on a reference, a raw pointer or a cell handle still ends the walk: that storage is not the binding's. `yo fix` wraps the name in `mut(...)`. Tests: `tests/mut-bindings.test.yo`.
