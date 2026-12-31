# Aborting a task with a pending `UnixListener.accept` leaks on a 6.18 kernel

**Severity:** S2 — a task that is aborted while its accept is pending leaks memory. It depends on the machine: develop's Linux battery is green, and one development box fails every time.
**Found:** 2026-12-24, by the coordinator, in the language suite of the v0.2.93 release branch. **Fixed:** 2026-12-28.

## Reproducer

```bash
yo test tests/net/unix.test.yo --parallel 1 --test-name-pattern 'accept is pending'
```

On Linux 6.18.58.1-microsoft-standard-WSL2 (x86-64):

```text
  ✗ aborting a task whose accept is pending releases it
    Memory leak detected:
1 failed
```

The published v0.2.92 with that tag's test file fails the same way, and so do seven compilers built from the branches of 2026-12-23, one of them from develop. So no change of v0.2.93 made it. The same test passes in the `ubuntu-latest` jobs of `test.yml` run 51372896147 (develop `54e6b7555f`).

## Root cause

The leak of `issues/fixed/2026-10-22-an-aborted-accept-leaks-its-peer-address-buffers.md`: `UnixListener.accept` took two buffers
for the peer's address from `malloc` and freed them after its await, which an aborted task never reaches. With
`--sanitize address -g` the report names both, 128 and 4 bytes, allocated in the accept's step function. The same test
failed in a `debian:stable-slim` container on a hosted runner (kernel 7.0.0-azure), so it is no matter of the kernel: the
jobs of `test.yml` set `YO_TEST_LEAK_VERDICT=0`, with which a leak is reported and fails no test.

## Fix

`UnixListener.accept` never used the address, so it no longer asks for one: the `accept` of the Io vtable takes
`.None` for it, which is `accept(fd, NULL, NULL)`. There is nothing left to free. The test passes on the box above: 8 of 8.
