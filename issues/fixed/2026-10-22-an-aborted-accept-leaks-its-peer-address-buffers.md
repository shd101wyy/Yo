# An aborted accept leaks its peer-address buffers

**Severity:** S3. Each task that is aborted while its `TcpListener.accept` is pending leaks 132 bytes, the 128-byte peer-address buffer and the 4-byte length cell.

**Status:** fixed (v0.2.99). `TcpListener.accept`, `Incoming.next` and `UdpSocket`'s `recv_from` (the same shape) own their address
buffers as `ArrayList` locals, which an abort drops with the task's frame. A pending operation the backend cannot take back at once keeps
the frame until it retires, and Windows' blocking accept writes into a buffer of its own, so nothing writes into a released one. Tests:
`tests/net/tcp.test.yo` and `tests/net/udp.test.yo` (the leak verdict).

> **2026-12-28: the Unix half is fixed.** `UnixListener.accept` never used the address and no longer asks for it, so it has no buffers. `TcpListener.accept` and `Incoming.next` (`issues/fixed/2026-12-08-incoming-next-leaks-its-two-malloc-buffers-on-an-aborted-accept.md`) use theirs and still leak. The text below is from before.

> Found 2026-10-22 by B3's Tier 1 gate (`feat/v2b-b3-std-explicit-copies`).
> It reproduces with develop `e30c0d8ed`'s own std and tree binary, so B3
> did not cause it. Machine: Linux x86_64 under WSL2, kernel
> 6.18.54.1-microsoft-standard-WSL2.

## Symptom

`yo test tests/net/unix.test.yo --parallel 1` fails 1 of 8 tests, the same way
on both runs:

```text
  ✗ aborting a task whose accept is pending releases it
    Memory leak detected:
    ==3265056==ERROR: LeakSanitizer: detected memory leaks
    Direct leak of 128 byte(s) in 1 object(s) allocated from:
    ...
    Direct leak of 4 byte(s) in 1 object(s) allocated from:
    ...
    SUMMARY: AddressSanitizer: 132 byte(s) leaked in 2 allocation(s).
```

The test (`tests/net/unix.test.yo`, "aborting a task whose accept is pending
releases it") binds a listener, spawns a task that awaits `accept`, aborts
that task, and then closes the listener. The test was added for
`issues/fixed/2026-10-14-windows-af-unix-accept-blocks-the-event-loop.md`.

Still so on 2026-12-06, on v0.2.84 and on the batch-1 union's stage 1 (`integ/v0285-b1` `8341f8109`,
`--allocator system`, leak verdict on): 7 passed, 1 failed, the same report. These 132 bytes are sometimes read
as `issues/fixed/2026-10-24-an-aborted-task-never-drops-its-by-value-captures.md`; that one is the capture drop,
fixed by v0.2.80, and a listener owned by a task aborted on a yield leaks nothing.

## Root cause

`UnixListener.accept` (`std/net/unix.yo`) takes its peer-address buffers
from `malloc` and frees them only after the await:

```yo ignore
addr_buf := (*u8)(malloc(usize(128)).unwrap());
addr_len := (*u32)(malloc(usize(4)).unwrap());
addr_len.* = u32(128);
client_fd := e.io.await(IO_unix.accept(fd, addr_buf, addr_len), e.io);
free(.Some((*void)(addr_buf)));
free(.Some((*void)(addr_len)));
```

An aborted task never resumes after its await, so the two `free` calls never
run. `TcpListener.accept` (`std/net/tcp.yo`) has the same shape. No test
aborts a pending TCP accept, so nothing reports it there.

## What a fix has to settle

Freeing the buffers on abort is safe only if the pending kernel operation is
cancelled, and the cancellation has completed, before the memory is released.
Until then the kernel may still write the peer address into it. So the fix
is either:

- the runtime's abort path cancels the pending accept and waits for that
  cancellation, and the buffers are then owned by the task, so they are
  dropped with it; or
- the I/O request owns the buffers and frees them when it completes,
  cancelled or not.

The same leak class was fixed for the HTTP read buffer in
`issues/fixed/2026-10-16-a-fetch-that-times-out-leaks-an-8-kib-buffer.md`
(#1453): `std/http/wire.yo` replaced its `malloc`/`free` pair with an owned
`ArrayList(u8)` local that lives in the state machine, so the machine's
dispose drops it on every exit path, abort included. That pattern is the
first option above for these two buffers; it still has to answer the
cancellation question for a pending `accept`.

The Windows half of the same abort path is
`issues/2026-10-20-an-abandoned-windows-blocking-accept-keeps-the-completion-port-open.md`.
The existing test is the regression test: it fails today and must pass after
the fix.
