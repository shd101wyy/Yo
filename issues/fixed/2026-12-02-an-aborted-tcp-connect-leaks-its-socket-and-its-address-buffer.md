# An aborted TCP connect leaks its socket and its address buffer

**Severity:** S1 — every task aborted while its `TcpStream.connect` is pending leaks one open socket descriptor and a 16-byte (IPv4) or 28-byte (IPv6) address buffer, so a long-running client that wraps its connects in `timeout(...)` runs out of descriptors.

**Status:** FIXED 2026-12-02 (lane v83-leaks, branch `v0283/leak-remeasure`). Found
re-measuring `issues/fixed/self-hosted-emit-leaks-remaining-classes.md` under
Linux LeakSanitizer: `tests/net/tcp.test.yo` was the only one of the umbrella's
files still failing, and its 16-byte block was this.

## Symptom

On develop `99011e747` (Linux x86_64, WSL2), a program that spawns a connect to
TEST-NET-1 (`192.0.2.1:81`, left pending by this network), aborts it and lets
the loop tick, N times (`tmp/tcp-abort.yo`, below; built with
`yo compile tmp/tcp-abort.yo --sanitize address --allocator system`, run as
`./tcp-abort N`):

```yo
// An aborted TcpStream.connect, N times (argv[1]).
pragma(Pragma.AllowUnsafe);
{ TcpStream } :: import("std/net/tcp");
{ SocketAddr, IpAddr } :: import("std/net/addr");
{ Exception, IoExn } :: import("std/error");
{ sleep } :: import("std/sys/timer");
{ args } :: import("std/env");
{ eprintln } :: import("std/fmt");
{ dup } :: import("std/libc/unistd");

one_round :: (fn(io : Io) -> unit)({
  addr := SocketAddr.new(IpAddr.V4(u8(192), u8(0), u8(2), u8(1)), u16(81));
  h := io.spawn(
    io.async((io : Io) => {
      task_exn := Exception(
        throw : (
          err -> {
            unwind(());
          }
        )
      );
      te := IoExn(io : io, exn : task_exn);
      stream := io.await(TcpStream.connect(addr, io), te);
      io.await(stream.close(io), te);
      return(());
    }),
    io
  );
  io.await(sleep(u64(20), io), io);
  h.abort();
  io.await(sleep(u64(20), io), io);
});

main :: (fn(io : Io) -> unit)({
  argv := args();
  n := match((argv(usize(1))).clone().parse(i32), .Ok(v) => v, .Err(_) => i32(1));
  mut(i) := i32(0);
  while((i < n), {
    one_round(io);
    i = (i + i32(1));
  });
  eprintln(`lowest free fd after ${n} rounds: ${unsafe(dup(int(0)))}`);
});
export(main);
```

```text
n=1: SUMMARY: AddressSanitizer: 16 byte(s) leaked in 1 allocation(s).
n=2: SUMMARY: AddressSanitizer: 32 byte(s) leaked in 2 allocation(s).
n=4: SUMMARY: AddressSanitizer: 64 byte(s) leaked in 4 allocation(s).
n=8: SUMMARY: AddressSanitizer: 128 byte(s) leaked in 8 allocation(s).
```

The same on `YO_IO_BACKEND=uring` and `YO_IO_BACKEND=epoll`. The lowest free
descriptor the program prints grows by one per round (6, 7, 9, 13 for
n = 1, 2, 4, 8; 5 after the fix), so the socket leaks too. The trace of each block:

```text
Direct leak of 16 byte(s) in 1 object(s) allocated from:
    #0 malloc
    #1 yo_id_11306062476121182057000000   (std/sys/tcp.yo make_sockaddr_in)
    #2 yo_id_17814285135271819361000000   (std/net/tcp.yo make_sockaddr)
    #3 _file____home_temp_132342019949131371620_resume   (TcpStream.connect's body)
    #4 _file____home_temp_122929475756529008840_resume   (the spawned task)
    #5 __yo_io_spawn_task
```

`std/async`'s `timeout` aborts its operand when the deadline fires, so
`timeout(TcpStream.connect(addr, io), limit, io)` against a host that does not
answer is this leak once per attempt.

## Root cause

`TcpStream.connect`'s async body (`std/net/tcp.yo`) held the new socket as a
raw `i32` and the address as an `IO_tcp.SockAddr` (a `malloc`'d buffer with no
`Drop`) across `e.io.await(IO_tcp.connect(...))`, and closed or freed them
only on the lines after it. An aborted task never runs those lines: the abort
drops what the state machine's slots own, and neither an `i32` nor a
`Drop`-less struct owns anything. `UnixStream.connect` (`std/net/unix.yo`) had
the same shape with a `UnixAddr`.

## Fix

The connect bodies own both resources from the moment they exist:

- `TcpStream.connect` builds its `TcpStream` right after `socket` returns
  (`_TcpStreamState`'s `Drop` already closes an unclosed descriptor), fills in
  the local address once the connect succeeds, and its error paths close
  through `close_sync`, which marks the state closed. `UnixStream.connect`
  keeps a `_UnixSocketState` local, and each error path marks it closed
  before awaiting its close, as `_close_unix` does.
- The address lives in a private `_OwnedSockAddr` / `_OwnedUnixAddr` whose
  `Drop` frees the buffer.

On io_uring an aborted task's frame is released only when the cancelled
operation's completion arrives (`__yo_ring_fd_future_cancel`), so the address
is freed after the kernel is done with it; epoll's `connect(2)` reads it
synchronously.

`TcpListener.bind` and `UnixListener.bind` keep the old shape: their awaits
(socket, setsockopt, bind, listen) never stay pending, so an abort can only
land in the tick one of them is in flight.

## Test

`tests/net/tcp.test.yo`, "aborting a task whose connect is pending closes its
socket": four aborted connects to TEST-NET-1 must leave the lowest free
descriptor where it was. Before the fix: `four aborted connects left 4
descriptors open`; after: passes. Where a network refuses TEST-NET at once the
connect has finished by the abort and the test holds trivially.
