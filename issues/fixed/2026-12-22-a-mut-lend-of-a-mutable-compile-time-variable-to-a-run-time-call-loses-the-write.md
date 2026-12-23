# A `&mut` lend of a mutable compile-time variable to a run-time call loses the write

**Severity:** S1 — wrong output in plain safe code, with no error and no warning.

Found 2026-12-22 by lane `v92-ref-place-origins`. Reproduces with v0.2.91.

## Reproducer

```yo
{ println } :: import("std/fmt");
set :: (fn(x : &mut i32) -> unit)({
  x.* = i32(8);
});
main :: (fn() -> unit)({
  mut(c) :: i32(7);
  set(&mut c);
  println(c.to_string());
});
export(main);
```

v0.2.91 prints `7`. The write lands in a stack temporary that holds a copy of the value.

## Cause

`c` is a compile-time variable: its reads are folded to the value the evaluator knows. `set` runs at run time, so the evaluator cannot know what it writes. `place_require_mut` (`src/evaluator/utils.yo`) asks only that the binding is declared `mut`.

The same lend of a constant that is not `mut` is E0917 (`issues/fixed/2026-12-22-a-lend-of-a-compile-time-constant-is-the-address-of-a-stack-temporary.md`).

## Fix

`_reject_compile_time_exclusive_lend` (`src/evaluator/calls/function.yo`): an exclusive lend of a place rooted in a compile-time variable is an error when the call runs at run time, and the help names the repair, `mut(c) := i32(7)`. The same call in compile-time code stays accepted.

## Tests

`tests/constant-lend.test.yo` ("a compile-time variable is not lent `&mut` to a run-time call").
