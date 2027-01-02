# A `mut(x)` pattern over an enum behind a borrow is an internal compiler error

**Severity:** S2 — a right program is refused, with an internal error.

**Status:** fixed (v0.2.100). v0.2.99 accepts the program, so it is in no release. Found 2027-01-02 beside `issues/fixed/2027-01-02-a-mut-borrow-of-a-read-only-place-in-a-form-no-rule-asks.md`.

## Reproducer

```yo
{ assert } :: import("std/assert");
E :: enum(A(n : i32), B);
W :: enum(Two(x : E, n : i32), One);
main :: (fn() -> unit)({
  w := W.Two(x : E.A(i32(1)), n : i32(2));
  (mut(i) : i32) = i32(0);
  match(
    &w,
    .Two(mut(x), _) => {
      match(
        &x,
        .A(n) => {
          i = n.*;
        },
        .B => ()
      );
    },
    .One => ()
  );
  assert(i == i32(1), "the copy");
});
export(main);
```

```text
error[E1301]: internal compiler error: the borrow checker has no verdict on `main` (refused: match-mut-copy, a `mut(name)` pattern copies a `E`, which is not Copy and is neither a struct nor a tuple)
```

## Cause

Through a borrow, `mut(x)` binds a copy of a part that has nothing to drop. The lowering made the copy of a type that is not `Copy` out of its fields, which an enum and an array do not have (`_rebuild`, `src/evaluator/yir-build/match.yo`). When the arm assigned `x` anew, it moved the part out of the borrow instead, and the part counted as moved.

## Fix

The bits of such a part are read through its address, as `__yo_ptr_read` reads them (`bits_of`, `src/evaluator/yir-build/places.yo`), and the part stays. It is a copy whether or not the arm assigns `x`.

Test: `tests/borrowed-match-binding-place.test.yo`, "a mut binding copies an enum and an array that are not Copy out of a borrow".
