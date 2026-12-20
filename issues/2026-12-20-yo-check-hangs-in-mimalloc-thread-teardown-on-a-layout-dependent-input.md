# `yo check` hangs in mimalloc's thread teardown on a layout-dependent input

**Severity:** S1 — the compiler hangs (no output, CPU-bound, flat RSS of about 236 MB) after its worker thread has finished a `check`; it never exits. The trigger is the exact allocation pattern: the same file under another name or in another worktree checks in 14–19 s.

**Found:** 2026-12-20, by lane `v91-k1` (K1's row P8, `tests/origins/unsound/k1-cell-store-ref-binding-pos.yo`). Seen with two stage 1 binaries, built from `4b2bab4999` and from `53a47ebac1` (both with the private v0.2.90 seed, mimalloc as `global_allocator` on Linux, `src/main.yo`). The `k1-cycle-pos` and `k1-cycle-reset-pos` checks on the `4b2bab4999` binary also ran for 19 and 113 CPU-minutes before they were killed, probably the same hang (not sampled).

## Reproducer

`issues/repros/2026-12-20-check-hangs-in-mimalloc-thread-teardown.yo` holds the program (P8 as yo fmt wrote it on 2026-12-20). The hang needs the file at the exact path
`/home/yiyiwang/Workspace/Yo-wt/v91-k1/tests/origins/unsound/k1-cell-store-ref-binding-pos.yo`:

```text
$ /usr/bin/time -f "%e s" timeout 900 ~/Workspace/Yo-wt/v91-k1-logs/stage1-yo check tests/origins/unsound/k1-cell-store-ref-binding-pos.yo --std-path ./std
Command exited with non-zero status 124
900.01 s
```

What did not hang (same binary, `53a47ebac1`): the same bytes as `tests/origins/unsound/zz-p8b.yo` (rc 0), as `tests/origins/zzt/k1-cell-store-ref-binding-pos.yo` (rc 0), and in the worktree `~/Workspace/Yo-wt/v91-k1-bld` at the row's own relative path (rc 0, 14.10 s); the file before `yo fmt` wrapped its `into_inner` line (rc 0, 16.84 s); the file with one more comment line (rc 0 twice, 18.67 s).

## Where it hangs

Run under gdb (attaching is not permitted on this box, so gdb starts the process and a SIGINT stops it after 45 s):

```text
Thread 2 "stage1-yo" received signal SIGINT, Interrupt.
0x00005555555800f6 in mi_theap_collect_ex ()
#0  0x00005555555800f6 in mi_theap_collect_ex ()
#1  0x000055555556c261 in _mi_thread_done ()
#2  0x00007ffff7297a90 in __nptl_deallocate_tsd () from .../glibc-2.40-224/lib/libc.so.6
#3  0x00007ffff729a841 in start_thread () from .../glibc-2.40-224/lib/libc.so.6
#4  0x00007ffff7322d2c in __clone3 () from .../glibc-2.40-224/lib/libc.so.6

Thread 1 (Thread 0x7ffff7dad600 (LWP 3830371) "stage1-yo"):
#0  __futex_abstimed_wait_common () from .../libc.so.6
#1  __pthread_clockjoin_ex () from .../libc.so.6
#2  0x00005555557a61f8 in main ()
```

The worker thread (`main` runs the compiler on a worker with a large stack and joins it) has returned from its body and is in mimalloc's thread-exit collection; `main` waits in `pthread_join`.

## Other symptoms, same binaries

Each of these depends on the path or the bytes in the same way, and reading the same file under another name gives a clean run:

- `check tmp/k1r.yo` (the cycle gate's reset row, with an `alloc` after the `reset`) printed its E0911 diagnostic, then did not exit: `timeout 300` ended it with rc 124. So the hang also follows a check that fails, not only one that succeeds.
- `check` of `tests/origins/unsound/k1-cycle-reset-pos.yo` at its own path in `~/Workspace/Yo-wt/v91-k1` died with SIGSEGV inside `mi_malloc`. The same happened with `YO_MAIN_STACK_MB=4096`, so it is not stack exhaustion.
- `compile` of `tests/origins/unsound/k1-cycle-pos.yo` at some paths aborted with `malloc returned None (at std/collections/array-list.yo:267:22)`. That was on both the `4b2bab4999` and the `53a47ebac1` binary. The same bytes under another file name compile, and the binary runs clean under ASan.

All three are seen only on inputs that exercise K1's cell lends (`Cell(Option(&(Node(p), p)))`). It is not known whether K1 or RN made the corruption, or only exposed one that was already there: develop's stage 1 cannot check these inputs, because they need K1.

## Root cause

Not traced past the stack. `mi_theap_collect_ex` (`vendor/mimalloc/src/theap.c`) visits every page the thread owns (`mi_theap_visit_pages`) to free or abandon it; a visit that never ends with flat memory points at a page queue that has become a cycle, which a heap corruption (a write past an allocation, a double free) in the compiler's own run would cause, and which only some allocation layouts expose. That the trigger depends on the path string and the file's bytes, not on what the check decides, fits a corruption whose victim moves with the layout. Next step: build the stage 1 with `--sanitize address` (or against the C library's heap, `src/main-system.yo`) and check the reproducer at that path.
