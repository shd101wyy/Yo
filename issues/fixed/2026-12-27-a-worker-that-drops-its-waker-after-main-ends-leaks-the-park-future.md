# A worker that drops its `Waker` after `main` has ended leaks the park's future

**Severity:** S3 — one 48-byte object at process exit; nothing is read or freed wrongly. It makes one test fail now and then under LeakSanitizer.

**Status:** fixed (v0.2.96).

## Reproducer

The last round of "the common ordering — owner drops its waker handle first, worker wakes later — still resumes promptly" in `tests/cross-thread-wake.test.yo`, as a program:

```yo
{ Park } :: import("std/async/waker");
{ Thread } :: import("std/thread");
{ Duration } :: import("std/time/duration");
{ sleep_blocking } :: import("std/time/sleep");

main :: (fn(io : Io) -> unit)({
  p := Park.new(io);
  w := p.waker();
  {
    wc := w.clone();
    _owner := w;
    _worker := Thread(unit).spawn({ wc }(tio : Io) => {
      sleep_blocking(Duration.from_millis(i64(5)));
      wc.wake();
      ()
    });
  };
  io.await(p.wait(io));
});
export(main);
```

The five-round form of the test, built with `--sanitize address`, failed in 67 of 200 runs with v0.2.94 and in 75 and 79 of 200 with two builds of v0.2.95 (the machine was loaded):

```
==3535886==ERROR: LeakSanitizer: detected memory leaks
Direct leak of 48 byte(s) in 1 object(s) allocated from:
    malloc
    __yo_rc_alloc
    __yo_waker_park_new
    __yo_user_main
```

## Cause

`wc.wake()` lets `main` go on, and the worker drops `wc` only afterwards. That drop is a foreign release: it is posted to the loop that made the park, and the loop's drain gives up the token's reference to the park's future. When `main` returns between the wake and the drop, no drain follows. The worker is detached (its handle was dropped), so nothing waits for it either.

With `sleep_blocking(Duration.from_millis(i64(50)))` as the last statement of `main`, 0 of 200 runs leak.

## Direction

Either the exit of the main thread's loop waits for the live wakers that a foreign thread holds, as a spawned thread's loop does, which would also make a program wait for a worker that never drops its handle; or the test joins its workers. The test should keep its worker handles and join them in any case: it is about the wake, not about the exit.

## Fix

The test keeps its workers and joins them, as every other test of that file does. As a program with AddressSanitizer, the five rounds
failed 35 of 300 runs before and 0 of 300 after.

The runtime is unchanged. `main` does not wait for a detached thread, and what such a thread still holds when the process ends is not
released; the park's future is one more such object. Waiting for live wakers at the end of `main` would keep a program alive for a worker
that never drops its handle.

**2026-12-28:** the runtime was at fault after all, and more than 48 bytes were at stake:
`issues/fixed/2026-12-28-a-waker-released-after-the-main-thread-ended-writes-into-its-freed-loop.md`.
