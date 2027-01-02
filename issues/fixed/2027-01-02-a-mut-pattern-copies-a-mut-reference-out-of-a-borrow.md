# A `mut(x)` pattern copies a `&mut` out of a borrow

**Severity:** S1 — safe code has two live `&mut` to one place: use after free.

**Status:** fixed (v0.2.100). v0.2.99 accepts the form with an `Option(&mut T)` as the payload (`tests/origins/unsound/mut-pattern-copies-an-option-of-a-mut-reference.yo`). It refuses the one below at its write (E0908), and builds after it accept both. Found 2027-01-02 by an independent reader.

## Reproducer

`tests/origins/unsound/mut-pattern-copies-a-holder-of-a-mut-reference.yo`:

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
H :: struct(m : &mut String);
E :: enum(W(h : H), N);
main :: (fn() -> unit)({
  mut(s) := String.from("a heap string that is long enough, one");
  e := E.W(h : H(m : &mut s));
  match(
    &e,
    .W(mut(h)) => match(
      &e,
      .W(mut(h2)) => {
        r := h.m.as_str();
        h2.m.* = String.from("x");
        println(r);
      },
      .N => ()
    ),
    .N => ()
  );
});
export(main);
```

`yo check` said OK, and under AddressSanitizer the program reads freed memory.

## Cause

Behind a borrow, `mut(x)` binds a copy of its part. The evaluator refused the copy (E0901) only for a part with something to drop (`type_contains_rc_cell_or_move_only`), and a `&mut` has nothing to drop. The lowering then made the second value field by field.

## Fix

A `mut(x)` pattern behind a borrow copies what `x := r.*` may copy out of the same borrow: a part that is `Copy`. Every other part is E0901 (`src/evaluator/exprs/match.yo`). The lowering copies nothing else and is a fault there (`_how`, `src/evaluator/yir-build/match.yo`). A plain struct that is not `Copy` is refused too: derive `Copy`, or bind it without `mut` and clone it.

Tests: `tests/origins/unsound/mut-pattern-copies-*.yo`, and `tests/borrowed-match-binding-place.test.yo`, "a mut binding of a borrowed match copies nothing that is not Copy".
