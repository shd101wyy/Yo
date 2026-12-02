# The raw-pointer flowability gate rejects `io` passed to a stream adapter's inner `next`

**Severity:** S1 — a valid program is rejected, and `std/async/stream.yo`'s own
`StreamTake.next` fails to check once it is instantiated.
`tests/async/combinators.test.yo` fails to compile as a whole (0 of 77 tests
run). Seed v0.2.82 and the AFA-2 compiler before #2247 accept it.

**Introduced by:** #2247 (the raw-pointer flowability gate judges the place a
write lands in), develop `58a2d87dd`.

## Reproducer

`tmp/fixme.yo`:

```yo
{ println } :: import("std/fmt");
{ Stream } :: import("std/async/stream");

Countdown :: struct(_n : i32);
impl(
  Countdown,
  Stream(
    Item : i32,
    next : (fn(self : &mut Self, io : Io) -> Impl(Future(Option(i32), Io)))(
      io.async({ self : &mut self.* }(io : Io) =>
        cond(
          (self._n <= i32(0)) => Option(i32).None,
          true => {
            v := self._n;
            self._n = (self._n - i32(1));
            Option(i32).Some(v)
          }
        ))
    )
  )
);
main :: (fn(io : Io) -> unit)({
  mut(s) := Countdown(_n : i32(5)).take(usize(2));
  a := io.await(s.next(io), io);
  println(`${a.is_some()}`);
});
export(main);
```

`yo check tmp/fixme.yo` with a develop `58a2d87dd` build:

```text
error: Passing 'io' (type 'Io') to a call that can store it through '(self._inner)': the value carries a raw pointer in its representation, so it must be rooted in storage that outlives '(self._inner)'. The argument is not flowable:
  io
...
note: raised here, inside the standard library
    --> std/async/stream.yo:269:43
    |
269 |           nx := io.await(self._inner.next(io), io);
```

## Root cause (not investigated further)

`self._inner.next(io)` is a `&mut self` method call on a field of an
`io.async` body's `&mut` capture, and `io` is the body's own `Io` parameter.
The gate treats the call as one that can store `io` through `self._inner`.
`io` is the async closure's parameter, which the gate does not count as rooted
in storage that outlives `self._inner`. Nothing in `Stream.next`'s signature
lets the callee keep `io` in `self`. Found while gating the AFA-2 fix
(`fix/develop-afa2-fut-value`); the owner of #2247 should decide whether the
gate or `Io`'s flowability is wrong.

## Test

`tests/async/combinators.test.yo` ("Test a consumer generic over Stream", and
the whole file through its one batch) fails on develop `58a2d87dd` and passes
before #2247.
