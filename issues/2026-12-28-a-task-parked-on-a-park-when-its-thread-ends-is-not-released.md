# A task that waits on a `Park` when its thread's program body returns is not released

**Severity:** S3 — a leak at the end of a thread: the task, what it captured and what its body holds. Drops that should run there do not run.

## Reproducer

```yo
{ Park } :: import("std/async/waker");
{ String } :: import("std/string");

main :: (fn(io : Io) -> unit)({
  p := Park.new(io);
  _h := io.spawn(
    io.async({ p }(io : Io) => {
      s := String.from("a string on the heap of the task, long enough");
      io.await(p.wait(io));
      s.len()
    })
  );
  io.await(io.async((io : Io) => ()));
  io.await(io.async((io : Io) => ()));
});
export(main);
```

`yo compile <file> --sanitize address`, then run it. It fails in every run, with no second thread involved:

```
SUMMARY: AddressSanitizer: 453 byte(s) leaked in 3 allocation(s).
```

A task that awaits a `spawn_blocking` whose call has not ended when `main` returns is the same case. There the worker's thread still reaches the task through the waker, so LeakSanitizer reports it only if the worker ends before the process does (977 bytes in 21 allocations). So is a task that waits for a `std/async/mutex` lock which another thread releases after `main` returned (700 bytes in 8 allocations).

## Cause

`docs/en-US/ASYNC_AWAIT.md` says that a task still pending when its thread's body returns is aborted and released. `__yo_async_thread_exit_release` (`src/codegen/async/runtime-core.yo`) does that for tasks on the ready queue, and each backend's teardown for tasks parked on a timer or an I/O operation. Nothing lists the operations that wait on a park: `__yo_async_park_op` links the operation to its token (`t->op`) and to nothing the thread can walk.

## Direction

Link the waiting tokens of a thread (two pointers in `__yo_waker_token_t`, set in `__yo_async_park_op`, cleared in `__yo_park_unlink`, both on the owner's thread), and let the exit release call `__yo_io_teardown_abort_waiters(t->op)` for each before it drains the ready queue. The drops of an aborted task can wake or cancel other parks, so walk until the list is empty. It costs 16 bytes per token and two writes per wait; check `plans/backlog/ALLOCATION_FREE_ASYNC.md`'s budgets.
