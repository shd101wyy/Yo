# `if` arms returning futures of different concrete types mix C pointer types

**Severity:** S2 — a valid program fails in the C compiler
(`incompatible pointer types assigning to '..._state_t *' from '..._sync_fut_t *'`).

Found while writing the regression tests for the §3.13 A2 review
(2026-10-13). It predates A2 and involves no borrow: the released seed
v0.2.59 fails the same way.

## Reproducer

```yo
{ yield } :: import("std/async");
{ println } :: import("std/fmt");
quick :: (fn(k : i32, io : Io) -> Impl(Future(i32, Io)))(
  io.async((io : Io) => (k * i32(10)))
);
later :: (fn(k : i32, io : Io) -> Impl(Future(i32, Io)))(
  io.async((io : Io) => {
    io.await(yield(io), io);
    k * i32(10)
  })
);
main :: (fn(io : Io) -> unit)({
  b := true;
  n := io.await(if(b, later(i32(2), io), quick(i32(2), io)), io);
  println(&n);
});
export(main);
```

```text
error: incompatible pointer types assigning to '_file____User_temp_71198369190761756701_state_t *'
from '_file____User_temp_176789355127225725091_sync_fut_t *' [-Werror,-Wincompatible-pointer-types]
```

## Root cause (suspected)

Both arms have the type `Impl(Future(i32, Io))`, so the evaluator accepts
the `cond`. In C, though, `later`'s body awaits and lowers to a state
machine (`..._state_t *`), while `quick`'s body does not and lowers to the
synchronous future (`..._sync_fut_t *`). The `cond` result slot takes the
first arm's C type, and the second arm is assigned into it unconverted.
Either the two arms must share one erased representation, or the evaluator
must reject arms whose `Impl(Future)` resolutions differ (an opaque type
names ONE concrete type, as in Rust, where `if b { a() } else { b() }` over
two `impl Future`s is a type error).

## Workaround

Await in each arm (`if(b, io.await(later(...), io), io.await(quick(...), io))`),
or make both arms call the same function.

## Fix

Fixed 2026-12-05 by ALLOCATION_FREE_ASYNC AFA-5. `Impl(Future(T))` is one concrete future per slot, like every `Impl(Trait)` (plans/backlog/ALLOCATION_FREE_ASYNC.md §2, rule 2), so two arms that yield two different futures are now a check-time error, E0630, at the arm whose future differs from the first. The C compiler never sees the mixed pointer types. To hold either future, box each arm (`BoxFuture.new(f)`), or await in each arm.

The reproducer (its imports respelled for today's std) now fails `yo check`:

```text
error[E0630]: Two different futures flow into one `Impl(Future(i32))` slot: `Impl(Future(i32))` is one concrete future, like every `Impl(Trait)`, and this one is another
   --> repro.yo:14:42
   |
14 |   n := io.await(if(b, later(i32(2), io), quick(i32(2), io)), io);
   |                                          ^^^^^
help: a slot holds one future; use `BoxFuture(i32)` to hold either: `BoxFuture.new(f)` for each
help: run `yo explain E0630` for more information
```

Tests: tests/async/box-future.test.yo ("two different futures cannot flow into one Impl(Future) slot": `cond`, `match`, a reassigned local and two `return`s), and the cli-case `tests/cli-cases/check-two-futures-cannot-share-one-slot`.
