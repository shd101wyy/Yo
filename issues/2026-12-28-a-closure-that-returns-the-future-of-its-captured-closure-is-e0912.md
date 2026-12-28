# A closure that returns the future of the closure it captured is E0912

**Severity:** S2: a program that compiled before the borrow checker's switch to the loans pass is refused, and it looks right.

- Filed: 2026-12-28, from the test of
  [`a-binder-under-the-future-result-of-a-closure-parameter-stays-abstract`](fixed/2026-12-03-a-binder-under-the-future-result-of-a-closure-parameter-stays-abstract.md),
  whose generic form of this program was refused in batch 13. No type parameter is needed.
- Status: open. Whether the loans pass is right to refuse it is not decided.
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

## What is known

- The future that `g(k)` returns here is `number`'s. It holds `k`, an `i32` by value, and no reference.
- The call passes a reference to `g`'s captures, and the pass takes the result to hold it. The type
  `Impl(Fn(k : i32) -> Impl(Future(i32)))` names no origin.
- A closure whose future does borrow what the closure captured by value is E0912 where it is written, before the switch and
  after it: `{ s, io }(k : i32) => io.async({ &s, k }(io : Io) => ...)` with `s : String`. If that holds for every closure, no
  future that `g(k)` returns can hold a reference to `g`, and the refusal is false. One such program was tried. An `FnMut` or an
  `FnOnce` parameter, a closure that captures by reference, and a `Dyn(Fn(...))` were not.

## What to write until then

Pass the closure itself: `run(g, io)`.

## Test

The case was `_forwards` in `tests/async-generic-future-return.test.yo`, "through a caller's own binder", and returns there with
the fix:

```yo
_forwards :: (fn(generic(U : Type), g : Impl(Fn(k : i32) -> Impl(Future(U))), io : Io) -> Impl(Future(U)))(
  io.async({ g }(io : Io) => io.await(_second_of({ g }(k : i32) => g(k), io)))
);
```

```yo
assert(io.await(_forwards({ io }(k : i32) => _number(k, io), io)) == i32(2), "through a caller's own binder");
```
