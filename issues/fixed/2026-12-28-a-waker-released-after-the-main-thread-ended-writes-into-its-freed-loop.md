# A `Waker` used by a detached thread after `main` returned writes into the main thread's freed event loop

**Severity:** S1 — memory unsafety from safe code: a program that has already finished its work can end with SIGSEGV, or write into memory that now holds something else.

**Status:** fixed (v0.2.96).

Found from a red `leak-verdict.yml` run: "the common ordering — owner drops its waker handle first, worker wakes later — still resumes promptly" in `tests/cross-thread-wake.test.yo` leaked 48 bytes. The leak and the crash are the same fault seen at two moments.

## Reproducer

```yo
{ Park } :: import("std/async/waker");
{ Thread } :: import("std/thread");
{ Duration } :: import("std/time/duration");
{ sleep_blocking } :: import("std/time/sleep");

main :: (fn(io : Io) -> unit)({
  p := Park.new(io);
  w := p.waker();
  _worker := Thread(unit).spawn({ w }(tio : Io) => {
    w.wake();
    sleep_blocking(Duration.from_millis(i64(100)));
    ()
  });
  io.await(p.wait(io));
});
export(main);
```

The worker releases `w` 100 ms after its wake. By then the process has normally ended, so the program looks right. It is not when the process lives a little longer than `main`: an `atexit` handler, a C++ static destructor, a sanitizer's report. `tests/async/wake-after-main.test.yo` holds the process with an `atexit` handler until the worker is through, so nothing depends on timing. Before the fix all five of its tests ended in

```
ERROR: AddressSanitizer: SEGV on unknown address
The signal is caused by a WRITE memory access.
    #0 __yo_waker_release
```

and the program above with 400 ms between the end of the body's thread and the end of the process ended with SIGSEGV in 5 of 5 runs without a sanitizer.

## Cause

The program body runs on a thread of its own with a 1 GiB stack (`__yo_main_thread_entry`), and that thread's event loop, `__yo_this_loop`, was a `_Thread_local`. A waker token holds the address of its owner's loop. Rule D7 (`plans/reference/PARALLELISM_RULES.md`) keeps a loop alive while something can still address it, but only a spawned thread obeys it: `__yo_async_wait_all` waits for the live wakers there, and `main` does not wait, on purpose. So a detached worker's last wake or release meets one of these:

1. **After the exit release has drained the inbox, before the thread ends.** The post links the token to an inbox that nobody drains again. The token's inbox reference is never dropped: 48 bytes leaked. With 400 ms at this point the program leaked them in 5 of 5 runs. This is what the red run saw. As a program, that test's five rounds with detached workers leaked in 104 of 300 runs before the fix and in 0 of 300 after, with nothing added to hold the process.
2. **After the thread has ended.** The stack and the thread-local storage are unmapped. `visitors`, the lock and the inbox are written through a dangling pointer: SIGSEGV on Linux. macOS and Windows allocate thread-local storage on the heap, so there it is a write after free.

`spawn_blocking` has the same hole when nobody awaits its future: the worker ends the blocking bracket on the loop it was called from (`__yo_async_blocking_end`).

So has `std/async/mutex`: `unlock` on another thread wakes the main thread's waiter through its `Waker`, after the loop is gone.

`issues/fixed/2026-12-27-a-worker-that-drops-its-waker-after-main-ends-leaks-the-park-future.md` made the test join its worker and left the runtime as it was, taking the 48 bytes for something a detached thread still held when the process ended. LeakSanitizer does not report what a live thread holds; it reported a token no thread held any more.

## Fix

`src/codegen/async/runtime-core.yo`, `src/codegen/functions/generation.yo`:

- The loop of the thread the program body runs on has static storage (`__yo_main_loop`), so its address is valid as long as the process. Every other thread keeps its `_Thread_local` loop. The entry point marks its thread (`__yo_is_main_thread`).
- A loop can be closed. The thread-exit release closes it under its lock before it drains the inbox for the last time. A post that finds the loop closed links nothing and takes no reference, so whoever drops the last handle or the park frees the token. A post that came first is drained as before.
- Windows' `__yo_io_notify` checks, reads and posts under the loop's lock, like the Linux and macOS ones: a notify can now meet `__yo_io_cleanup` on the main thread.

`main` still does not wait for a detached thread.

## Test

`tests/async/wake-after-main.test.yo`: a wake and a release, a release alone, two workers on one park, a release after an awaited wake, and an unawaited `spawn_blocking`, all after the body returned.

## Is there more of this kind?

Read for other objects of the main thread that another thread can reach after `main` returned; nothing else was found:

- The runtime's other thread-local objects are used by their own thread only. No address of one is handed out: the loop is what a waker token and `spawn_blocking`'s bracket hold.
- A thread pool, its queues and its workers' slots are heap objects freed by the last worker or the join.
- Windows' pool workers (a blocking accept, a pipe write) hold a heap record and the completion port, and the teardown leaves both alone while a worker is out.
- A borrow of a `thread_local` cannot be sent to a thread (E0909), and one cannot hold a value that needs a drop.

The leak of a task that is still parked at that moment is fixed too: `issues/fixed/2026-12-28-a-task-parked-on-a-park-when-its-thread-ends-is-not-released.md`.
