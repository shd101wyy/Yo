# A write to an idle pipe allocates its FIFO on IOCP

**Severity:** S3 — no wrong result: on Windows a pipe write that finds no write already queued on its pipe takes one `malloc` and one `free` for the pipe's FIFO record, a per-call allocation beside the cell that VERDICTS-119's census of IOCP's per-call allocations (F13) did not list, so "0 mallocs per std I/O call" would have had a Windows exception after AFA-9 Generation B.

**Status:** FIXED on `v0290/afa9-gen-a` (AFA-9 Generation A). Found 2026-12-14 while reading every `__yo_malloc` of `src/codegen/async/runtime-io-windows.yo` for the lane's IOCP items (VERDICTS-119 Q9-4). Read from the source; not run (no Windows box on the lane).

## Symptom

[`VERDICTS-119`](../../plans/verdicts/VERDICTS-119-afa9.md) F13 lists what a Windows call allocates besides its cell: a `__yo_win_pipe_read_t` per parked pipe read, a block per wide path, a registry node per socket. A pipe write allocates too. `std/process`'s `Command` writes a child's stdin through an anonymous pipe, and each write that is not queued behind another (the common case: one write at a time) does:

```c
w = (__yo_win_pipe_writer_t*)__yo_malloc(sizeof(__yo_win_pipe_writer_t));
```

in `__yo_win_pipe_write_start` (`src/codegen/async/runtime-io-windows.yo`, base `0fdf76f05`), and `__yo_win_pipe_writer_release` frees it with `__yo_free(w)` as soon as the FIFO empties, i.e. when that write completes. So every such write is one heap block more than its cell.

## Reproducer

Read, not run: no Windows box. A loop of `N` writes to a child's stdin through `std/process`, each awaited before the next, on `--allocator fixed --heap-size 4M --debug-heap`, would report about `2 × N` allocations (the cell and the FIFO) before AFA-9 Generation A and `N` with it (the cell, until Generation B starts the write in place). The emitted-C assertion below is the regression test that runs on Linux.

## Root cause

A pipe's writes run one at a time on a pool worker, queued in a per-pipe FIFO (`__yo_win_pipe_writer_t`: the pipe handle, the head on the worker, the tail). The FIFO record was created when a write found no FIFO for its pipe and freed when its last write completed, so a pipe written one write at a time created and freed it on every write. The IOCP backend's other records (`__yo_win_overlapped_t`) are already pooled on a per-thread free list.

## Fix

`v0290/afa9-gen-a`: retired FIFOs go to a per-thread free list, `__yo_win_pipe_writer_free`. `__yo_win_pipe_write_op` (the in-place body of the write, formerly `__yo_win_pipe_write_start`) takes one from it before it falls back to `__yo_malloc`; `__yo_win_pipe_writer_release` unlinks an emptied FIFO and retires it instead of freeing it; `__yo_io_cleanup` frees the list. Bounded by the most pipes written at once, like the overlapped pool. The FIFO is per loop thread and never crosses a thread (the worker sees only the OVERLAPPED), so the list needs no lock.

## Tests

`tests/internal/uring-runtime.test.yo`, "windows runtime: a pipe read, a pipe write, an operation's path and a socket take no heap block of their own": the write body reuses a retired FIFO (`w = __yo_win_pipe_writer_free;`) and an emptied FIFO is retired, not freed. Both assertions fail on the base (the FIFO is `__yo_malloc`'d and `__yo_free`'d) and pass on the fix. Only the emitted C is checked here; the Windows leg of `native.yml` runs the process suites (`tests/sys/process.test.yo`, `tests/process`) through the new code.
