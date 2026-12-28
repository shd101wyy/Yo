# `for(&arr, …)` and `for(&mut arr, …)` do not walk an `Array(T, N)`, so an array of non-`Copy` values has no `for` at all

**Severity:** S2 — a valid walk is rejected for the one container that the diagnostic sends to a value form which is itself a defect for move-only elements.

- Filed: 2026-12-16 from the language-feature gap audit (G6, N16).
- Status: fixed.
- Related, not a duplicate: `issues/fixed/2026-10-25-the-value-form-over-an-array-of-move-only-elements-is-e0901.md` (the value form `for(xs, x => …)` over `Array(T, N)` of move-only `T`). The E0610 text below is deliberate and points at that form, so the two defects close the loop: the borrowed form is absent, and the form it names is broken. Fixing either one restores a walk; the borrowed form is the one that matches `ArrayList`.

## Reproducer

`tmp/fixme.yo`:

```yo
{ assert } :: import("std/assert");
main :: (fn() -> unit)({
  arr := [i32(1), i32(2), i32(3)];
  mut(t) := i32(0);
  for(&arr, x => {
    t = (t + x.*);
  });
  assert(t == i32(6), "for over &Array");
});
export(main);
```

`yo check tmp/fixme.yo --std-path ./std`, tree binary `yo 0.2.89` (`75fb98bd8`) over the std of `92858b5c8`, 2026-12-16:

```text
error[E0610]: A borrowed `for(&xs, …)` / `for(&mut xs, …)` walks a collection implementing `IntoIterator` for `&C` / `&mut C`, and `Array(i32, 3)` has no such impl (a `HashSet` or `PriorityQueue` has only the read walk `for(&xs, …)`: writing an element in place would break its order). Walk a `String`'s characters with `for(s.chars(), c => …)`, and an `Array(T, N)` or an iterator chain with the value form `for(xs, x => …)`.
  --> tmp/fixme.yo:11:3
  |
11 |   for(&arr, x => {
  |   ^
help: run `yo explain E0610` for more information
```

`for(&mut arr, x => …)` is the same error.

## Root cause

`Array(T, N)` has no `IntoIterator` impl for `&Array` or `&mut Array`; the borrowed `for` needs one (`ArrayList`, `Deque`, `HashMap` and the other std collections have it). `Array`'s length is a type argument, so the impl is `impl(generic(T : Type, N : usize), Array(T, N), …)` over a borrowed iterator that walks `N` elements.

## Test

Lands with the fix: rows in `tests/array.test.yo`: `for(&arr, …)` reads each element, `for(&mut arr, …)` writes each in place, and the same over an array of a move-only `Drop` element with an exact drop count. The E0610 message is trimmed to name only the remaining unsupported shapes, with its `tests/cli-cases/` golden re-recorded.

## Fixed, 2026-12-28

`std/prelude` implements `IntoIterator` for `&Array(T, N)` and `&mut Array(T, N)`, over the
array's `[T]` view, as Rust's `impl IntoIterator for &[T; N]` does. Tests:
`tests/array.test.yo`, "Array iter - borrowed walks read and write in place" and "Array iter
- borrowed walk over move-only elements drops nothing". E0610's text still names
`Array(T, N)` among the sources of the value form only; that sentence is in the compiler.
