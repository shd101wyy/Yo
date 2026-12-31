# The C integer abort tests time out on arm64: each probe writes a 4 GiB core

**Severity:** S3 — `tests/c-int-arithmetic-abort.test.yo` times out on develop's arm64 job, so the
native battery is red.

**Found by:** develop's native battery, run 51650900056, job "test suite (ubuntu-24.04-arm) shard 3/4"
(2026-12-24): "signed C types abort on overflow, a zero divisor and MIN / -1" was still running after
60 s. The same file takes about 6 s on x64.

## Measured

On an `ubuntu-24.04-arm` runner, with that job's compiler and environment
(`YO_MAIN_STACK_MB=4096`), one probe of the test binary at a time:

| probe | time |
| --- | --- |
| returns | 11 ms |
| aborts | 9.5–10.4 s |
| aborts, `ulimit -c 0` | 9.5 s |
| aborts, `YO_MAIN_STACK_MB=8` | 138 ms |

`/proc/sys/kernel/core_pattern` is `|/usr/lib/systemd/systemd-coredump …`, and `strace` shows the whole
time between the delivery of `SIGABRT` and `killed by SIGABRT (core dumped)`.

## Cause

Not a hang: every probe aborts with its message. The core of a probe holds the main thread's stack, 4 GiB
in that job, and the kernel writes it through the pipe to the handler. A piped `core_pattern` ignores
`ulimit -c`. The first test has 44 probes.

## Fix

A probe installs a `SIGABRT` handler that leaves with `_Exit`, so no core is written; the parent requires
that exit code, which shows `abort()` ran. The file then passes 5/5 in 12–13 s on the same runner.
