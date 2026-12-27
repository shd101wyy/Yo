# A returned future points into a parameter that C passes by value

**Severity:** S1: the checker accepts a program that reads a frame that returned (ASan: stack-use-after-return). In
v0.2.94.

**Status:** fixed (v0.2.95). Found on 2026-12-27 beside
[the future of a closure value](2026-12-27-the-future-of-a-closure-value-does-not-hold-what-the-closure-borrows.md).

## Reproducer

```yo
{ println } :: import("std/fmt");
S :: struct(a : i64, b : i64);
make :: (fn(s : &S, io : Io) -> Impl(Future(i64)))({
  r := &s.b;
  io.async({ r }(_e : Io) => r.*)
});
main :: (fn(io : Io) -> unit)({
  s := S(a : i64(7), b : i64(8));
  n := make(&s, io);
  println(io.await(n));
});
export(main);
```

`h := H(r : &s.*)` captured as `{ h }` does the same.

## Root cause

C passes `s` by value. A future keeps its own copy of such a parameter only for a capture-list entry that borrows it
whole (`_lent_param_capture_fields`, `src/codegen/exprs/async.yo`). `_register_borrowing_future`
(`src/evaluator/calls/function.yo`) refused to return the future only when the borrow came through a captured closure.
A captured reference to a field of the parameter, and a captured struct that holds a reference to it, point into the
frame too.

## Fix

`_closure_keeps_parameter` states which borrows the codegen copies; any other borrow of such a parameter makes the
future impossible to return (E0909). A place behind a box of the parameter, or behind a reference that it holds, is not
in the frame and stays accepted.

A struct that holds a reference to an element of a collection parameter (`H(r : &xs(usize(0)))`) is refused too, though
the element is on the heap: its origin names the whole parameter. Capture the parameter itself instead.

Tests: `tests/origins/unsound/future-holds-a-{field-of,holder-over}-a-copied-parameter.yo` and
`future-holds-a-field-of-a-copied-parameter-pos.yo`.
