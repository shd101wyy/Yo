# The parked-`recv` CLI fixture hangs when one `recv` takes two sends' bytes

**Severity:** S3 (a test fixture; the compiler, std and the runtime are right).

**Found:** 2026-12-22, lane v92-v121, `cli-diff-test.sh --shard 3/4` on macOS arm64: two lanes' runs hung for more than
30 minutes in `tests/cli-cases/afa9b-std-io-calls-allocate-nothing`, `P=park`.

## Reproducer

The fixture's program with `N=2` is enough on macOS; `N=1` ends:

```text
P=park N=1 ./app   rc=0
P=park N=2 ./app   no exit (killed after 3 s); the main thread waits in kevent
```

## Root cause

`_parked_recvs` awaited `recv(a, buf, 16)` `count` times while `_late_sends` sent `count` single bytes on the same stream
socket. A stream has no message boundaries: when two sends finish before the parked `recv` runs, that `recv` returns both
bytes, and the last `recv` of the loop waits for a byte nobody sends. The case passes on Linux (io_uring and epoll);
on kqueue the second send can come first.

## Fix

`_parked_recvs` asks for one byte per `recv`, so the counts always match. With it, `P=park` ends on macOS at
`N` = 1, 2, 3, 10, 1200 and 2400. The expected output is unchanged; the golden's hash of
`main.yo` is re-recorded.
