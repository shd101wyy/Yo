# An early `try` or `return` between `Mutex.lock` and `Mutex.unlock` (`std/async/mutex`) leaves the lock held

**Status: FIXED** (2026-12-28). `Mutex.with_lock_async(section, io)` runs a section that awaits and releases the lock however the section ends (the `_AsyncUnlocker` of `with_lock`). It is the closure-scoped shape `std/sync` has, not the guard sketched below: std has no guards (`STD_RUST_ALIGNMENT.divergences`). `lock`/`unlock` stay, documented as untied. Tests: `tests/async-mutex.test.yo`.

**Severity:** S2 — the one critical section that may span an `await` has no structural release, so an ordinary error path leaves the mutex locked and every later `lock` waits for it with nothing to wake it; the documented usage pattern is the one that does it.

- Filed: 2026-12-17 from the Hylo study (`plans/backlog/HYLO_ADOPTION_CANDIDATES.md` §3.1 "The gap that is left", H1; Q3).
- Status: open. Reproduced 2026-12-17: compiled and run with the tree binary `yo 0.2.89` (a stage 1 of `92858b5c8`) against this tree's `std`.
- Not probed: that a second task's `lock` then waits forever (a held lock with an empty queue has no waker to run, so it follows from the output below), and that an aborted task holding the lock leaves it held too.

## Reproducer

`tmp/fixme.yo`:

```yo
{ assert } :: import("std/assert");
{ println } :: import("std/fmt");
{ Mutex } :: import("std/async/mutex");
{ yield_now } :: import("std/async/waker");
import("std/async");

Fail :: enum(Bad);

// The section spans an await, so `with_lock` (a synchronous body) cannot be
// used: `lock` and `unlock` are called directly, and an early `try` leaves
// between them.
step :: (fn(ok : bool) -> Result(unit, Fail))(
  cond(ok => .Ok(()), true => .Err(.Bad))
);
work :: (fn(m : &Mutex(i64), ok : bool, io : Io) -> Impl(Future(Result(unit, Fail))))(
  io.async({ m : &m.*, ok }(io : Io) => {
    io.await(m.lock(io));
    io.await(yield_now(io));
    try(step(ok));
    m.unlock();
    .Ok(())
  })
);

main :: (fn(io : Io) -> unit)({
  m := Mutex(i64).new(i64(0));
  r := io.await(work(&m, false, io));
  println(`failed: ${match(r, .Ok(_) => false, .Err(_) => true)}`);
  println(`locked after the early try: ${m.is_locked()}`);
  assert(!m.is_locked(), "the lock is released on every way out of the section");
});
export(main);
```

`yo compile tmp/fixme.yo --std-path ./std -o fixme && ./fixme` (the C compiler's `_FORTIFY_SOURCE` warning is left out):

```text
failed: true
locked after the early try: true
the lock is released on every way out of the section (at tmp/mutex_try.yo:29:3)
rc=134
```

`yo check` accepts the program: nothing says that `try` leaves the frame between the two calls. (The probe file is `tmp/mutex_try.yo`, hence the path in the assertion message.)

## Root cause

`lock` returns `Future(unit)` (`std/async/mutex.yo:294`): acquiring is a side effect on the mutex's core, and releasing is a separate call, `unlock` (`:352`). Nothing ties the two to a frame, so any exit between them (a `try`, a `return`, an aborted task) skips the release. The release-on-every-exit machinery exists only inside the synchronous `with_lock`, through a private holder whose `Drop` releases (`_AsyncUnlocker`, `std/async/mutex.yo:204-215`: "so the async lock is let go on every way out of the section's frame"), and its body "cannot await". The module doc advertises the span-awaits form (`lock` ... `unlock`) as the reason the type exists.

## Fix direction

Step 1 of the Hylo study's H1, no new surface: `lock_guard(self : &Self, io : Io) -> Impl(Future(MutexGuard(T, self)))`, a holder whose `Drop` releases (the `_AsyncUnlocker` shape) and whose `get`/`get_mut` are projections. The first probe is a holder with a `Drop` bound in an `io.async` body and live across an `io.await`. Until then the module doc's example should say that a `try` or `return` between the calls leaves the lock held, and prefer `with_lock` where the section does not await.

## Test

Lands with the fix: `tests/async-mutex.test.yo` rows for the program above (the lock is free after the early `try`, after an early `return`, and after the guard's frame is aborted), written against the guard.
