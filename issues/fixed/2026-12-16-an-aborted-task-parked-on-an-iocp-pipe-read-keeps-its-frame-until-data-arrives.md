# An aborted task parked on an IOCP pipe read keeps its frame until data arrives

**Severity:** S2 — on Windows, aborting a task that waits on an empty anonymous pipe (a child's stdout or stderr) does not end the wait: the task stays Aborting, and a join of it, `timeout` over it or `select` against it, returns only when the child writes or closes the pipe, so a `timeout` of a pipe read does not fire at its deadline.

**Status:** FIXED on `v0291/afa9-gen-b` (AFA-9 Generation B). Recorded as an open item by AFA-9 Generation A (`plans/backlog/ALLOCATION_FREE_ASYNC.md`, "AFA-9 Generation A, built"), filed 2026-12-16 by the Generation B lane that fixes it. Read from the source and the emitted C; not run (no Windows box on the lane).

## Symptom

An anonymous pipe cannot use overlapped I/O, so the IOCP runtime never hands a pipe read to the kernel: an empty pipe parks the read on `__yo_win_pipe_reads`, and `__yo_poll_and_fs_event_tick` retries it with `PeekNamedPipe` until data arrives or the write end closes (`src/codegen/async/runtime-io-windows.yo`, `__yo_async_read_op`). The parked read holds a reference to its operation and sets no `cancel_fn`. An abort asks the operation to cancel (`__yo_async_io_cancel`); with no cancel function the answer is "not retired", so the task goes Aborting (-4) and is released only when the tick completes the read. Every wait on the aborted task waits that long too: `JoinHandle.await`, the join inside `timeout` and `select`, and the abort walk of a parent.

Since Generation B the operation is a field of the frame that awaits it, so the frame itself cannot be released or reused until then (the lingering rule, `plans/reference/IO_INTERFACE_AND_STD_RUNTIME.md` §3); before, a cell kept the operation, and the task waited the same way.

## Reproducer

Read, not run. On Windows:

```yo ignore
{ Command, Stdio } :: import("std/process/command");
{ timeout } :: import("std/async");
{ Duration } :: import("std/time/duration");
main :: (fn(io : Io) -> unit)({
  // A child that writes nothing for a minute, its stdout a pipe.
  cmd := Command.new("powershell").arg("-Command").arg("Start-Sleep 60").stdout(Stdio.Piped);
  child := io.await(cmd.spawn(io)).unwrap();
  // Returns after about 60 s (the child exits and closes its stdout), not after 100 ms.
  _r := io.await(timeout(child.read_stdout_to_end(io), Duration.from_millis(i64(100)), io));
});
export(main);
```

## Root cause

The parked pipe read has no cancel path: `__yo_async_read_op` parks it without setting `future->cancel_fn`, and nothing but the tick's successful retry or the loop's cleanup takes a record off `__yo_win_pipe_reads`.

## Fix

A cancel function for the parked read, `__yo_win_pipe_read_cancel`, set when the read parks. Nothing is in flight in the kernel (the tick does the read), so the cancel is synchronous: it unlinks the record, completes the operation with `-ECANCELED`, gives back its pending slot and its reference, and retires the record to the free list, and `__yo_async_io_cancel` then marks the operation aborted. The tick clears `cancel_fn` when it completes a read, as the blocking accept's completion does. The loop's cleanup aborts every task parked on a pipe read through a snapshot of the reads; since an abort now takes a read off the list and drops the list's reference, and one abort can reach another parked task (a parent's abort walk), the snapshot holds a reference of its own to each read until every abort is done.

## Tests

`tests/internal/uring-runtime.test.yo`, "windows runtime: an aborted parked pipe read is taken back at once": the read op sets the cancel function when it parks, the cancel unlinks the record, completes it `-ECANCELED` and releases its pending slot, reference and record, the tick clears the cancel function of a completed read, and the cleanup's snapshot holds its own reference to each read across the aborts. It fails before the fix (no cancel function is emitted) and passes after. The Windows leg of `native.yml` runs the process and pipe tests (`tests/process.test.yo`, `tests/sys/pipe.test.yo`) through the new code; the lane compile-checked it only.
