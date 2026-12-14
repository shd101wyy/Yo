# IOCP's overlapped pool and its parked pipe reads are not released at loop cleanup

**Severity:** S3 — a Windows thread that ran an event loop leaves its pooled `__yo_win_overlapped_t` records, and any pipe read still parked, allocated when it exits: a bounded leak per exited thread (the most operations that thread had in flight at once), invisible where it matters most because LeakSanitizer does not run on Windows. And a loop that re-initializes on the same thread inherits the stale parked reads: the cleanup zeroes the pending count, so when the tick later completes one of them, its decrement wraps the unsigned count and `__yo_has_pending_io` reports work forever.

**Status:** FIXED on `v0290/afa9-gen-a` (AFA-9 Generation A). Found 2026-12-14 by the same lane while adding the pipe-read and pipe-write free lists to `__yo_io_cleanup` (`src/codegen/async/runtime-io-windows.yo`); the re-initialization underflow was added by the lane's second reader. Read from the source; not run (no Windows box on the lane).

## Symptom

Every other per-thread pool of the async runtimes is drained when the loop tears down, which is also the thread-exit path (`__yo_async_thread_exit_release` calls `__yo_io_cleanup`): the ring's fd nodes and datagram records (`__yo_ring_fd_teardown`), the epoll pending records, the kqueue registrations and slot table (asserted by `tests/internal/uring-runtime.test.yo`, "every backend arms the thread-exit hook at init; the macOS cleanup frees its tables"), the timer nodes, and on IOCP since AFA-9 Generation A the pipe-read and pipe-write records. Two IOCP lists are not:

1. `__yo_win_overlapped_t`'s free list, `__yo_win_ov_free_list`. It is pushed by `__yo_win_free_overlapped` and popped by `__yo_win_alloc_overlapped`, and nothing else names it: `git grep -n __yo_win_ov_free_list -- src` finds the declaration and those two functions only.
2. The parked pipe reads, `__yo_win_pipe_reads`. `__yo_io_cleanup` aborts the tasks parked on timers and on blocking accepts and releases what those hold, then zeroes `__yo_pending_io_count`; a pipe read still parked keeps its record and the reference it holds to its operation, and stays on the list. A loop initialized again on the thread retries it from `__yo_poll_and_fs_event_tick`, and its completion's `__yo_pending_io_count--` (in `__yo_io_wake_continuation`) runs on the zeroed `size_t`.

## Reproducer

Read, not run. A Windows program that starts a thread whose body awaits file or socket I/O (each `ReadFile`/`WriteFile`/`WSARecv`/`WSASend` takes an overlapped from the pool and returns it), and a second one parked on a read of an empty anonymous pipe when the thread ends. On a debug heap the first leaves one `__yo_win_overlapped_t` per operation that was in flight at once, the second one `__yo_win_pipe_read_t` and its operation.

## Root cause

`__yo_io_cleanup` (`src/codegen/async/runtime-io-windows.yo`) has no drain for either list. The overlapped pool predates the thread-exit release; the parked pipe reads are retried by `__yo_poll_and_fs_event_tick`, which the cleanup never runs again.

## Fix

As proposed, on `v0290/afa9-gen-a`:

1. Drain `__yo_win_ov_free_list` in `__yo_io_cleanup` with `__yo_free`. The list holds only retired records: an overlapped a pool worker still writes into (a pipe write or an abandoned blocking accept) is not on it until its post is dequeued, and the cleanup already leaves those allocated on purpose.
2. Before zeroing the pending count, abort each task parked on a pipe read through `__yo_io_teardown_abort_waiters` (a snapshot, as for the timers), then mark each read done, release its operation and return its record to `__yo_win_pipe_read_free`, which the cleanup now frees.

## Tests

`tests/internal/uring-runtime.test.yo`, "windows runtime: the cleanup releases the overlapped pool and every parked pipe read": the cleanup's body aborts the tasks parked on pipe reads, takes each read off its list, releases its reference, retires its record, and frees the overlapped pool. It fails before the fix and passes after. The Windows leg of `native.yml` runs `tests/sys/pipe.test.yo` and `tests/thread.test.yo` through the new code; the lane compile-checked it only.
