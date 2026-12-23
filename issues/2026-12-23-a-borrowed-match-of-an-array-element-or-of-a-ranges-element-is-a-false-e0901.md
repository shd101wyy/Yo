# A borrowed `match` of an array's element, or of an element read through a range, is a false E0901

**Severity:** S2 — a valid program is rejected. The scrutinee only lends the field, and the error says that it cannot be
copied. Nothing is unsound: with a `Copy` field the same programs compile and read the right element.

- Filed: 2026-12-23 (from the review of `v0293/slices`).
- Status: open. v0.2.92 rejects the array form too; an element read through a range is new with views of `[T]`.

## Reproducer

```yo
{ ArrayList } :: import("std/collections/array-list");
{ String } :: import("std/string");
{ println } :: import("std/fmt");
Item :: struct(name : String);
main :: (fn() -> unit)({
  arr := [Item(name : String.from("a")), Item(name : String.from("bc"))];
  mut(xs) := ArrayList(Item).new();
  xs.push(Item(name : String.from("a")));
  println(match(&xs(usize(0)).name, s => s.len())); // accepted
  println(match(&arr(usize(1)).name, s => s.len())); // E0901
  println(match(&xs(usize(0) .. usize(1))(usize(0)).name, s => s.len())); // E0901
});
export(main);
```

```text
error[E0901]: use of moved value: cannot copy `arr(usize(1)).name`, whose type `String` is move-only, and it cannot be moved either: it is a field of another value, …
```

Binding the view first is accepted: `w := &xs(usize(0) .. usize(1)); match(&w(usize(0)).name, …)`.

## Cause

`_is_index_place` (`src/evaluator/calls/index-trait.yo`) decides whether such a scrutinee is read in place.
`_place_chain_type`, which it asks, follows an element step only through an `Index` impl:

- an `Array`'s element is built in, so the chain ends there;
- the step through a range is not followed by an element step, whether the range is written, bound, a field or a call. A
  bound view of the same range is. The exact step was not traced.

## Expected

All three print a length, as the `ArrayList` element does today
(`issues/fixed/2026-11-05-a-borrowed-element-field-scrutinee-is-e0901.md`).
