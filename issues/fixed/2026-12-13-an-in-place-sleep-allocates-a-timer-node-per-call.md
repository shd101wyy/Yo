# The in-place `sleep` allocates a timer node per call

**Severity:** S3 — no wrong result: an in-place `sleep` costs one `malloc` and one `free` of a 32-byte timer node per call, so "0 mallocs per executor operation" was true in cells but read 1 in mallocs. Found while measuring AFA-9a (VERDICTS-119 F8); the same finding as `issues/2026-12-13-a-sleep-allocates-its-timer-entry-on-iocp-and-wasm.md` on the two runtimes this fix does not cover.

## Symptom

A `sleep` awaited inside an `io.async` body starts its operation in place (AFA-8: no I/O cell), and yet each call asks the heap for a timer node. `scripts/bench/async-chain.yo`'s malloc column at N = 100,000 read `timeout` **1.00** mallocs per iteration on io_uring and on epoll before this fix (`~/Workspace/Yo-wt/v89-afa9a-logs/mallocs-before.tsv`, labelled `measure.sh label=before`, 2026-12-13T10:58:39, base `b3b858fbd`); the other modes read `chain` 0.00, `select` 0.00, `spawn` 0.00, `pingpong` 2.00, `yield` 0.00, `mutex` 2.00. `pingpong` and `mutex` are the park-token finding, `issues/fixed/2026-12-13-a-blocked-channel-operation-and-a-contended-mutex-lock-allocate-a-park-token.md`.

The `-D YO_ASYNC_STATS` counter never saw it: `io_cells` counts `__yo_io_cell_alloc` only, and the timer node is a `__yo_rc_alloc` of its own. 300 one-millisecond sleeps in a task (`issues/repros/2026-12-13-afa9a-park-token-and-timer-node/sl.yo`) read `io_cells=0`, `ops_in_place=300`, and mallocs **7 → 308**, on both backends (`~/Workspace/Yo-wt/v89-afa9a-logs/sl-before.txt`).

## Reproducer

`issues/repros/2026-12-13-afa9a-park-token-and-timer-node/sl.yo` (in-tree: `issues/repros/2026-12-13-afa9a-park-token-and-timer-node/sl.yo`): N one-millisecond sleeps in one task, N from the environment. Compiled and run by `~/Workspace/Yo-wt/v89-afa9a-logs/measure.sh`:

```sh
nix develop . --command bash -c '
  <stage-1> compile issues/repros/2026-12-13-afa9a-park-token-and-timer-node/sl.yo --std-path ./std --optimize 2 --cc clang -D YO_ASYNC_STATS -o sl
  clang -shared -fPIC -O2 -o afa9-mallocs.so issues/repros/2026-12-13-afa9a-park-token-and-timer-node/afa9-mallocs.c   # counts libc malloc/calloc/realloc/free
  YO_ASYNC_STATS=1 YO_IO_BACKEND=uring N=300 LD_PRELOAD=./afa9-mallocs.so ./sl'
```

`scripts/bench/async-chain.yo` mode `timeout` measures the same through a combinator. The cli case below is the regression test.

## Root cause

`__yo_timer_arm` allocated the node per call, and expiry or cancel freed it: `__yo_timer_t* t = (__yo_timer_t*)__yo_rc_alloc(sizeof(__yo_timer_t));` at `src/codegen/async/runtime-io-linux.yo:1984` and `src/codegen/async/runtime-io-macos.yo:1084` on `b3b858fbd` (the two copies of the timer heap), with `__yo_free(t)` at expiry (`__yo_timer_finish`) and in `__yo_timer_teardown` (`:1957` and `:2026` on Linux). Every timer is an `__yo_timer_t` of 32 bytes; there is no node pool, unlike the epoll and kqueue pending records and the continuation pool.

## Fix

`66e456496` (on `v0289/afa9a`; AFA-9a, VERDICTS-119): a `_Thread_local` `__yo_timer_free` list per runtime. `__yo_timer_take` pops a node and falls back to `__yo_rc_alloc`; `__yo_timer_give` pushes one, and every free site now gives the node back — `__yo_timer_finish` (expiry and cancel both reach it) and the loop of `__yo_timer_teardown` — which then drains the list before freeing the heap array (`src/codegen/async/runtime-io-linux.yo:1898-1912`, `:1981`, `:2050-2058`; `src/codegen/async/runtime-io-macos.yo:1002-1016`, `:1082`, `:1150-1158` the same). `__yo_timer_arm` re-fills every field, so a recycled node carries no stale state. A timer is never handed to another thread (the heap's reference to its future is non-atomic), so the list is taken, given and drained on the loop's own thread, and the teardown is also the thread-exit path.

The fix is Linux and macOS only, which is what VERDICTS-119 scoped. IOCP (`__yo_win_timer_add`, `runtime-io-windows.yo`) and wasm (`__yo_wasm_timer_add`, `runtime-io-wasm.yo`) still `__yo_malloc` their timer entry per call; that residual is tracked open at `issues/2026-12-13-a-sleep-allocates-its-timer-entry-on-iocp-and-wasm.md` (S3) and is not in this PR.

## Tests

`tests/cli-cases/afa9a-sleep-and-park-recycle-their-nodes/` builds its fixture on the fixed-region heap with `--debug-heap` and runs N = 0 and N = 300 sleeps (or parks), printing the allocation difference from the exit report. Goldens recorded from this head after reading the kept sandbox (`run/stdout.raw`):

| Probe | Before | After |
| --- | --- | --- |
| cli case, sleep, fixed-heap allocations beyond N = 0 | 302 (12 → 314, `case-before.txt`) | **3** (the timer heap's array, its first node, the continuation that resumes the task) |
| 300 sleeps in a task, shim mallocs (`sl-before.txt` → `sl-after.txt`) | 7 → 308 | **7 → 9** |
| `repro-sleep`, fixed-heap, N = 0 → N = 300 (`repro-before.txt` → `repro-after.txt`) | 6 → 308 | **6 → 9** |
| `scripts/bench/async-chain.yo` mode `timeout`, mallocs/iter (`mallocs-before.tsv` → `mallocs-after.tsv`) | 1.00 | **0.00** |

Instructions per iteration, callgrind, N = 100,000 (`bench-before.txt` → `bench-after.txt`): `timeout` 1,661 → **1,506**. The rest of the table moved by the park-token fix or not at all: `chain` 220 → 220, `select` 924 → 924, `spawn` 198 → 198, `pingpong` 3,078 → 2,852, `yield` 622 → 626, `mutex` 3,734 → 3,484.

The cli case is green on this head (`gate-g1/status`: `PASS 6`, the case among the six), and the ASan async suite that sleeps (`tests/sys/timer.test.yo` 7/7, `tests/async-await.test.yo` 290/290 among 21 files, `gate-g1/status`) reports no leak.
