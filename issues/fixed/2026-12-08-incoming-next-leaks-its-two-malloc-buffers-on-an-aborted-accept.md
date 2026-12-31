# `Incoming.next` leaks its two `malloc`ed buffers when its accept is aborted

**Severity:** S3 — each aborted `next` of `listener.incoming()` leaks 132 bytes (a 128-byte address buffer and a 4-byte length); a server loop of `select(incoming.next(io), shutdown)` leaks one pair per losing round, which grows without bound only on a long-lived server that races many rounds.

**Status:** fixed (v0.2.99). `TcpListener.accept`, `Incoming.next` and `UdpSocket`'s `recv_from` (the same shape) own their address
buffers as `ArrayList` locals, which an abort drops with the task's frame. A pending operation the backend cannot take back at once keeps
the frame until it retires, and Windows' blocking accept writes into a buffer of its own, so nothing writes into a released one. Tests:
`tests/net/tcp.test.yo` and `tests/net/udp.test.yo` (the leak verdict).

Filed 2026-12-08 from VERDICTS-101. **Found by reading the source; the reproducer below was not run.**

## Where

`std/net/tcp.yo`, `Incoming`'s `next` (lines 296-341). Lines 310-311 `malloc` `addr_buf` (128 bytes) and `addr_len` (4 bytes); line 313 `io.await`s `IO_tcp.accept(…)`; lines 336-337 `free` both after the await. If the `next` future is aborted while the body is at line 313, AFA's abort walk drops the body's initialised locals, but a raw pointer (`*u8`, `*u32`) has no drop, so neither buffer is freed. The kernel may also still hold the pointers while the accept lingers (AFA §4), which is why the free cannot simply move into the abort path.

`TcpListener.accept` (lines 393-420) has the same shape (`malloc` at 397-398, await at 400, frees on the paths after it); an aborted `accept` future is the same leak. It was not examined beyond that reading.

## Expected reproducer (not run)

```yo ignore
{ TcpListener } :: import("std/net/tcp");
{ timeout } :: import("std/async/index");
{ Duration } :: import("std/time");

main :: (fn(io : Io) -> unit)({
  listener := TcpListener.bind(/* a loopback address, port 0 */).unwrap();
  mut(inc) := listener.incoming();
  // No client connects: the accept is pending, `timeout` aborts the `next`. Repeat to see the growth.
  mut(i) := i32(0);
  while(i < i32(1000), {
    _ := io.await(timeout(inc.next(io), Duration.from_millis(u64(1)), io));
    i = (i + i32(1));
  });
});
```

The `bind` call is a placeholder; the real argument list needs filling in when the test is built.

Built with `--sanitize address --allocator system`, expected: LeakSanitizer reports about 1000 allocations of 128 bytes and 1000 of 4 bytes (132 000 bytes) from `Incoming.next`'s two `malloc` sites.

## Root cause

Raw `malloc` buffers owned by an `io.async` body with no drop on an abort path. The abort walk releases values, not pointers. The fix is a type that frees on drop (so the walk releases it, and the operation's linger rule still protects the memory), or moving the buffers into the operation's own state. That is a std design choice for the fix, not this filing.

## Test

A test that runs the loop above under the ASan leak check (the repo's `compile`-test leak verdict) and expects no leak. It fails before the fix with the leak report above and passes after it.
