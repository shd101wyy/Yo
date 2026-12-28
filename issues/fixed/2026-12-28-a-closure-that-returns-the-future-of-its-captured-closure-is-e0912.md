# A closure that returns the future of the closure it captured is E0912

**Severity:** S2: a program that compiled before the borrow checker's switch to the loans pass is refused, and it looks right.

- Filed: 2026-12-28, from the test of
  [`a-binder-under-the-future-result-of-a-closure-parameter-stays-abstract`](2026-12-03-a-binder-under-the-future-result-of-a-closure-parameter-stays-abstract.md),
  whose generic form of this program was refused in batch 13. No type parameter is needed.
- Status: fixed 2026-12-28. The refusal was false.
- The compiler from before the switch accepts it.

## Reproducer

Expected output `1`.

```yo
{ println } :: import("std/fmt");
run :: (fn(f : Impl(Fn(k : i32) -> Impl(Future(i32))), io : Io) -> Impl(Future(i32)))(
  io.async({ f }(io : Io) => io.await(f(i32(1))))
);
through :: (fn(g : Impl(Fn(k : i32) -> Impl(Future(i32))), io : Io) -> Impl(Future(i32)))(
  io.async({ g }(io : Io) => io.await(run({ g }(k : i32) => g(k), io)))
);
number :: (fn(k : i32, io : Io) -> Impl(Future(i32)))(io.async({ k }(_io : Io) => k));
main :: (fn(io : Io) -> unit)({
  println(io.await(through({ io }(k : i32) => number(k, io), io)));
});
export(main);
```

```text
error[E0912]: Cannot return a value holding a reference to `g`: this is a by-value capture, stored in the closure, which may end before the reference does, and a result may point only into what the caller passed in.
   --> forward-plain.yo:6:61
   |
 6 |   io.async({ g }(io : Io) => io.await(run({ g }(k : i32) => g(k), io)))
   |                                                             ^
```

## Root cause

`_closure_receiver` (`src/evaluator/loans/derive.yo`) gave the result of every closure call, where no parameter of the slot can
lend, two things: what the closure holds, and the loan by which the closure itself is lent for the call. The second says that
the result may point into the closure's own record, so it could not outlive the closure. `g(k)` returns `number`'s future,
which holds `k` and `io` and nothing of `g`.

No future is needed. `once :: (fn(f : Impl(Fn() -> &String)) -> &String)(f())` was refused in the same way at a closure that
returns what it borrows.

An `Fn` closure cannot return a reference into its own record:

- A reference to a by-value capture is E0912 at the closure's literal. Tried: the capture itself, in an `Option`, through a type
  variable, behind a `Box(Dyn(Fn))`, a `Box`'s and an `Rc`'s content, a list's element, through a function that returns its
  parameter, a pattern binding, and a future that borrows the capture.
- A reference made from a `&mut` capture makes the closure an `FnMut` (E0913 at an `Fn` slot), and so does a captured struct that
  holds a `&mut` and has a destructor.

## Fix

The loan goes into the result of an `FnMut` call only, where two live results may both be made from one `&mut` capture. What the
closure holds goes into the result of both, so a result still ends with what the closure borrowed (E0911).

## Tests

- `tests/origins/facts/review/closure-call-*` and `future-of-a-captured-closure-*`: each accepted shape with its refused twins.
- `tests/async-generic-future-return.test.yo`: `_forwards`, and "the future of a closure outlives the closure".
- `tests/internal/loans-derive.test.yo`: the facts of an `Fn` and of an `FnMut` call.
