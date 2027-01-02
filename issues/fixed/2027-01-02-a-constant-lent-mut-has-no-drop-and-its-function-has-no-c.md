# A constant lent `&mut` has no drop, and its function is not compiled

**Severity:** S2 (a correct program does not compile)
**Status:** fixed (v0.2.100)

## Reproducer

```yo
{ String } :: import("std/string");
f :: (fn(a : &mut Option(String)) -> unit)({
  a.* = .None;
});
main :: (fn(io : Io) -> unit)({
  f(&mut Option(String).None);
});
export(main);
```

```
error[E1301]: internal compiler error: there is no C for the function __yo_user_main: unlowered: a finding of rule V8
```

E1510 through the LLVM backend. `Option(String).None.take()` is the same. The releases before compiled the
program, and leaked what such a call wrote: with `a.* = .Some(…)` LeakSanitizer finds the text in the binary of v0.2.96.

## Cause

The evaluator mints a temporary for the value of a call and schedules its drop. A constant has neither: the builder puts one with
drop glue in a temporary of its own where the `&mut` needs a place, and nothing drops what the call then writes there.

For a variant without a payload the builder also lent a copy of that temporary (`_written_through`,
`src/evaluator/yir-build/calls.yo`, which is there for the one read-only object of a constant that owns nothing). Rule V8 knows
that a local which was given `.None` holds nothing, and did not know it of the copy: that was the error. The leak was older.

## Fix

- What is in a temporary of its own is lent as it is.
- The builder knows the temporaries that hold a constant it lent `&mut` (`Lower.lent_constants`). Each is dropped at the end of its
  statement, or where its region ends or is left before that.

Tests: `tests/mut-of-a-constant.test.yo`.
