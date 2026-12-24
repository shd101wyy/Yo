# Aborting a task with a pending `UnixListener.accept` leaks on a 6.18 kernel

**Severity:** S2 — a task that is aborted while its accept is pending leaks memory. It depends on the machine: develop's Linux battery is green, and one development box fails every time.
**Found:** 2026-12-24, by the coordinator, in the language suite of the v0.2.93 release branch.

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

Not established. The report names no allocation. The test spawns a task that owns the listener, lets it reach `listener.accept(io)`, aborts it and awaits it. What differs between the two machines is the kernel, and with it possibly the backend or the order in which the completion of the cancelled accept arrives; if the program ends before that completion is read, its record is never freed.

## Next step

Build the test with `--sanitize address` on such a machine to get the allocation's stack, and print which I/O backend runs and whether the cancelled accept's completion arrives before the loop ends. `tests/net/tcp.test.yo` has the same shape: compare.
