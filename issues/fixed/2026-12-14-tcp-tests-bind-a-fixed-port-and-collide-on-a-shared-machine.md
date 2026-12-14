# TCP tests bind a fixed port and collide on a shared machine

**Severity:** S3 — two runs of a socket test file on one machine (parallel lanes, CI shards, the forced-epoll leg beside the default one) fail with `bind = -98` (EADDRINUSE) or `unexpected error`; a rerun alone passes.

## Symptom

`tests/sys/tcp.test.yo`'s "TCP echo server-client" bound the fixed loopback port
19877 and connected to it. Seen 2026-12-14 in a lane's forced-epoll re-gate
(`~/Workspace/Yo-wt/v89-afa8c-logs/regate/epoll-sys-tcp-alone.txt`):

```
yo: error: 1 test(s) failed
  ✗ TCP echo server-client
    Test failed with exit code 6
      server fd = 5
      setsockopt = 0
      bind = -98
    Assertion failed. (at std/assert.yo:39:17)
```

The same file had three more fixed ports (19878, 19886, 19887), and so did every
other socket test file: `tests/sys/udp.test.yo` (19880–19884),
`tests/net/tcp.test.yo` (19900–19914, 19934), `tests/net/udp.test.yo`
(19910–19919), `tests/http/http.test.yo` (19840–19855, 19960–19982),
`tests/http/http-limits.test.yo` (19985–19989) and `tests/http/server.test.yo`
(19970–19983).

## Reproducer

Run one file twice at once. On develop `8f192757d` with the v0.2.88 seed, two
concurrent runs of `tests/net/tcp.test.yo` failed 2 and 5 of 26 tests:

```
$ yo test tests/net/tcp.test.yo --parallel 1 -v & yo test tests/net/tcp.test.yo --parallel 1 -v; wait
  ✗ TCP echo with write String
    Test failed with exit code 6
    unexpected error (at std/prelude.yo:9202:18)
  ✗ TCP read_to_end gets all data
    Test failed with exit code 6
    unexpected error (at std/prelude.yo:9202:18)
```

(`.expect("unexpected error")` on `TcpListener.bind`: the other run holds the port.)

A run is not even safe alone on this box: WSL2 with `networkingMode=Mirrored`
shares the port space with the Windows host, and on 2026-12-14 port 19877 could
not be bound by any process (`python3 -c "…s.bind(('127.0.0.1',19877))"` →
`OSError: [Errno 98] Address already in use`) while `ss -tan` and
`/proc/net/tcp` showed no socket on it. With the port taken, "TCP echo
server-client" fails with `bind = -98` every time.

## Root cause

The tests picked their listening ports by hand. A fixed port is a machine-wide
resource: a concurrent run of the same file (or of a sibling file that picked
the same number, or of an unrelated program, or of the host OS under mirrored
networking) owns it, and `SO_REUSEADDR` only lifts `TIME_WAIT`, not a live
listener. Nothing in the tests needs a particular port; each only needs to
connect to the port it bound.

## Fix

Every listener binds port 0 and the test reads the port the kernel assigned
back, then connects (or builds its URL) with that:

- `tests/sys/tcp.test.yo`, `tests/sys/udp.test.yo`: a `_local_port(fd)` helper
  reads it with `std/sys/sockinfo`'s `getsockname` (as `tests/sys/sockinfo.test.yo`
  does); `_stream_pair` no longer takes a port. UDP clients bind port 0 too.
- `tests/net/tcp.test.yo`, `tests/net/udp.test.yo`: `listener.local_addr()` /
  `socket.local_addr()` (both read the bound address back since STD_API_AUDIT
  C2). Assertions that compared against the literal port compare against the
  bound one.
- `tests/http/*.test.yo`: `port := server.local_addr().port` (or the
  listener's) right after the bind, and the URLs are template strings
  `` `http://127.0.0.1:${port}/…` ``. "serve loops until stop(); local_addr
  reports the bound port" now asserts the reported port is not 0; its fetches
  reach the server only through that port.

No fixed listening port is left under `tests/` or `std/` (the remaining
`u16(8080)`-style literals are address-formatting tests and doc comments that
never bind).

## Verification

Every changed file, two concurrent runs, on the default backend and with
`YO_IO_BACKEND=epoll`, inside `nix develop`, v0.2.88 seed: all pass (sys/tcp
9/9, sys/udp 6/6, net/tcp 26/26, net/udp 11/11, http-limits 6/6, server 13/13,
http 55/55, each in both runs on both backends). The pre-fix
`tests/net/tcp.test.yo` run the same way: 24/26 and 21/26.
