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

A variant without a payload is a constant, whose one object is read-only, so the builder lends `&mut` a copy of it
(`_written_through`, `src/evaluator/yir-build/calls.yo`). A constant of a type with drop glue is in a temporary already, one that
the evaluator minted and whose drop it scheduled. That temporary was copied too. The call wrote to the copy, which nothing
drops: rule V8. A type with no drop glue (`Option(i32)`) was right.

## Fix

What is in a temporary of its own is lent as it is, and the scheduled drop releases what the call wrote there.

Tests: `tests/mut-of-a-constant.test.yo`.
