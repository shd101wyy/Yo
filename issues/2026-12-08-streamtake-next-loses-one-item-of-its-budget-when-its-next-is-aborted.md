# `StreamTake.next` loses one item of its budget when its `next` is aborted

**Severity:** S3 — `s.take(n)` yields fewer than `n` items after one of its `next` futures is aborted at the upstream await (`timeout(t.next(io), d, io)` or the losing side of `select`); the stream is otherwise usable, so the loss is silent but bounded to one item per abort.

Filed 2026-12-08 from VERDICTS-101. **Found by reading the source; the reproducer below was not run.**

## Where

`std/async/stream.yo`, `StreamTake`'s `next` (lines 262-281). Line 267 tests `self._remaining > usize(0)`, line 268 decrements it, and only then (line 269) awaits `self._inner.next(io)`. An abort that lands while the body is at that `io.await` runs AFA's abort walk and ends the body; the decrement has been made and no item was produced.

## Expected reproducer (not run)

```yo ignore
{ Channel } :: import("std/async/channel");
{ timeout } :: import("std/async/index");
{ Duration } :: import("std/time");

main :: (fn(io : Io) -> unit)({
  ch := Channel(i32).new(usize(4));
  mut(t) := ch.clone().take(usize(2));
  // The channel is empty: the upstream await never resolves in time, so `timeout` aborts the `next`.
  r := io.await(timeout(t.next(io), Duration.from_millis(u64(10)), io));
  assert(r.is_err(), "timed out");
  _ := ch.try_send(i32(1));
  _ := ch.try_send(i32(2));
  // `take(2)` should still deliver 1 and 2. Expected after the abort: `.Some(1)` and then `.None`,
  // because `_remaining` went 2 -> 1 at the aborted call.
  a := io.await(t.next(io));
  b := io.await(t.next(io));
  assert(a.is_some() && b.is_some(), "take(2) lost an item to the aborted next");
});
```

The names and signatures (`Duration.from_millis`, `main`'s shape, `try_send`'s result) are written from memory of the std API and need adjusting when the test is built.

## Root cause

The decrement is a side effect on `self` placed before the suspension point. A `next` that must survive an abort (as `select(incoming.next(io), shutdown)` and `timeout(s.next(io), d, io)` assume of a hand-written stream) must commit its state change only after the await, or undo it on the abort path. `StreamSkip` (line 290 onward) should be read for the same shape; it was not examined.

## Test

`tests/async-stream.test.yo` (or the file that now holds `StreamTake`'s tests) gains the case above. It fails before the fix (`b` is `.None`) and passes after it, with the decrement moved after the await (`nx.is_some()` then `_remaining - 1`) or restored on abort.
