# A program whose background task sleeps in a helper function aborts when `main` returns

**Severity:** S1 — a valid program ends with SIGABRT (exit code 134) after it has done its work. v0.2.95 does it.

**Status:** fixed (v0.2.96).

## Reproducer

```yo
{ Duration } :: import("std/time/duration");
{ sleep } :: import("std/time/sleep");

_heartbeat :: (fn(io : Io) -> Impl(Future(unit)))(
  io.async((io : Io) => {
    io.await(sleep(Duration.from_millis(i64(1)), io));
    io.await(sleep(Duration.from_millis(i64(5000)), io));
  })
);
main :: (fn(io : Io) -> unit)({
  _h := io.spawn(
    io.async((io : Io) => {
      io.await(_heartbeat(io));
      i32(1)
    })
  );
  io.await(sleep(Duration.from_millis(i64(20)), io));
});
export(main);
```

```
panic: an operation is still referenced when the frame it was started in is released
```

Without the helper, with `sleep` awaited by the task itself, the program ends well.

## Cause

When a thread ends, the backend's teardown aborts the tasks parked on its timers and I/O operations (`__yo_io_teardown_abort_waiters`). It held a reference to the operation across the abort, to look at it afterwards. Since the operation lives in the frame that awaits it (`plans/reference/ALLOCATION_FREE_ASYNC.md`, AFA-8), the abort releases that frame when it is a child frame inside the task, and a frame whose operation is still referenced is a panic. A task's own root frame is released later, with its block, which is why the direct `sleep` worked.

The timer teardown of Linux and macOS had a second fault: its loop compared with the timer count, which each abort lowers, so with several sleeping tasks some were not aborted. They leaked, and their drops did not run.

## Fix

`__yo_io_teardown_abort_waiters` takes the whole list. An operation in a frame is held by its task, whose block the frame is in, and one of its own cell by a reference. All are held before the first abort, because one abort can release another operation of the list. Every backend's teardown calls it once with its snapshot.

Test: `tests/async/task-release-at-exit.test.yo`, "a task that joins a sleeping task" and "sleeping tasks, some of them in a helper's frame".
