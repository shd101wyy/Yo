# A task that waits on a `Park` when its thread's program body returns is not released

**Severity:** S3 — a leak at the end of a thread: the task, what it captured and what its body holds. Drops that should run there do not run.

**Status:** fixed (v0.2.96).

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

## Fix

`src/codegen/async/runtime-core.yo`: a token whose operation waits is linked into its thread's list (`__yo_parked`), set in `__yo_async_park_op` and cleared in `__yo_park_unlink`, both on the owner's thread. The exit release aborts the tasks of that list before it drains the ready queue.

The same test found two more tasks that were left:

- A task suspended in `yield_now`. The exit release now completes the pending yields, which queues their tasks for the drain.
- A task that joins a task aborted there (`io.await(child.join(io))`), whatever the child waited for. The drain aborted the join wait instead of completing it, and an aborted wait queues nobody.

A token is 64 bytes now (48 before). `scripts/bench/async-chain.yo`, clang `-O2`, user instructions per iteration, before and after: a contended `Mutex` pair 3402 and 3488, a channel round trip 2778 and 2832, a spawn with one park and its wake 1049 and 1070, about 20 for each wait on a park. `chain`, `select`, `timeout`, `spawn` and `yield` are unchanged. The cycles of all of them differ by less than the noise between runs.

Test: `tests/async/task-release-at-exit.test.yo`. An `atexit` handler compares the number of drops, so it needs no leak verdict. Ten of its eleven tests fail without the fix.
