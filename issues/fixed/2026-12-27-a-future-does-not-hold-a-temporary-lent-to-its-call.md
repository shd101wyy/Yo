# A future does not hold a temporary lent to the call that made it

**Severity:** S1: the checker accepts a program that reads freed memory (ASan: heap-use-after-free). In v0.2.94.

**Status:** fixed (v0.2.95). Found on 2026-12-27 beside
[the future of a closure value](2026-12-27-the-future-of-a-closure-value-does-not-hold-what-the-closure-borrows.md).

## Reproducer

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
show :: (fn(s : &String, io : Io) -> Impl(Future(unit)))(io.async({ s }(_e : Io) => println(&s.*)));
main :: (fn(io : Io) -> unit)({
  n := show(&(String.from("a string that is long enough for the heap") + String.from("x")), io);
  io.await(n);
});
export(main);
```

The string is dropped at the end of the statement that binds `n`. A reference returned by a call over the same
temporary is refused (`r := id(&String.from("abcd"))`, E0911).

## Root cause

`_future_call_lends_into` (`src/evaluator/calls/function.yo`) records the places a call lends to the future it makes.
A temporary is no place, so a `&` or `&mut` argument that is one, and a temporary receiver, recorded nothing.

## Fix

A lent temporary is recorded as the temporary root that a reference result already uses, and the binding rule refuses
the future (E0911). A future that is awaited in the statement that made it is accepted, as before.

Tests: `tests/origins/unsound/future-holds-a-{lent-temporary,temporary-receiver}{,-pos}.yo`.
