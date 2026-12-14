# A blocked channel operation and a contended `Mutex.lock` allocate a park token

**Severity:** S3 — no wrong result: every `Park.new(io)` that a blocked channel send or receive and a contended `Mutex.lock` build costs one `malloc` and one `free` of a 64-byte token, so a channel round trip and a `Mutex.lock` iteration read 2 mallocs while their cell count read 0. Found while measuring AFA-9a (VERDICTS-119 F7, F8).

## Symptom

A park started in place is cell-free (AFA-8), yet the token that is the park's state came from the heap. `scripts/bench/async-chain.yo`'s malloc column at N = 100,000 before this fix read `pingpong` **2.00** and `mutex` **2.00** mallocs per iteration on io_uring and on epoll (`~/Workspace/Yo-wt/v89-afa9a-logs/mallocs-before.tsv`, labelled `measure.sh label=before`, 2026-12-13T10:58:39, base `b3b858fbd`); `timeout` read 1.00, which is the timer-node finding `issues/fixed/2026-12-13-an-in-place-sleep-allocates-a-timer-node-per-call.md`. The `-D YO_ASYNC_STATS` counter read `io_cells` 0.00 in both modes (`bench-before.txt`), because a token is a `__yo_rc_alloc`, not an I/O cell.

The two reproducers isolate it. `issues/repros/2026-12-13-afa9a-park-token-and-timer-node/repro-park.yo` (N parks, each woken by its own waker before it waits) on the fixed-region heap with `--debug-heap`: 6 → **306** allocations at N = 0 → 300, and under the malloc shim 7 → **307**; both backends (`~/Workspace/Yo-wt/v89-afa9a-logs/repro-before.txt`). The predecessor's before-build of the cli case's fixture reads 12 → **312** (`~/Workspace/Yo-wt/v89-afa9a-logs/case-before.txt`).

## Reproducer

`scripts/bench/async-chain.yo` modes `pingpong` and `mutex` at N = 100,000 under the counting `malloc` shim (`issues/repros/2026-12-13-afa9a-park-token-and-timer-node/afa9-mallocs.c`), driven by `~/Workspace/Yo-wt/v89-afa9a-logs/measure.sh`. `issues/repros/2026-12-13-afa9a-park-token-and-timer-node/repro-park.yo` is the smaller shape:

```sh
nix develop . --command bash -c '
  <stage-1> compile issues/repros/2026-12-13-afa9a-park-token-and-timer-node/repro-park.yo --std-path ./std --optimize 2 --cc clang \
      --allocator fixed --heap-size 4M --debug-heap -o repro-park
  YO_IO_BACKEND=uring N=300 ./repro-park    # exit report: "N allocations"'
```

`~/Workspace/Yo-wt/v89-afa9a-logs/repro.sh` runs it at N = 0 and N = 300 on both backends and both heaps. `pingpong` is a channel round trip, `mutex` a contended `Mutex.lock`; the three in-tree callers of `Park.new` are `std/async/channel.yo:133` and `:139` and `std/async/mutex.yo:272`.

## Root cause

`Park.new(io)` reached `__yo_waker_park_new`, which allocated the token per park: `__yo_waker_token_t* t = (__yo_waker_token_t*)__yo_rc_alloc(sizeof(__yo_waker_token_t));` at `src/codegen/async/runtime-core.yo:782` on `b3b858fbd`, and `__yo_waker_token_unref` freed it when its last reference dropped. A blocked channel send or receive and a contended lock each build one `Park`, so each costs one 64-byte block.

The token has two kinds of holder that finish in either order — the waker handle the user code holds and the owner loop's inbox — so more than one thread can drop the last reference: a cloned `Waker` handle may be released on any thread. That is why the free could not simply become a thread-local push.

## Fix

`66e456496` (on `v0289/afa9a`; AFA-9a, VERDICTS-119): a `_Thread_local` `__yo_waker_token_free` list in `src/codegen/async/runtime-core.yo:183`. `__yo_waker_park_new` takes a token from it (re-filling every field, `:799-813`) and `__yo_waker_token_unref` gives the token back **only when its last release runs on the owner loop's own thread** (`t->owner == __yo_loop_self()`); a release on any other thread keeps `__yo_free`, byte-for-byte as before, because only the owner may touch a thread-local head (`:930-943`). The list is drained at the end of `__yo_async_free_cont_pool`, after `__yo_io_cleanup`, whose aborts can drop Parks (`:355-366`) — the same place and the same thread as the continuation pool, which is also the thread-exit path.

The alternative — a foreign last release gives the block to the giving thread's list — was not taken: it needs `__yo_async_arm_thread_exit()` on that thread and lets blocks migrate between threads.

## Tests

`tests/cli-cases/afa9a-sleep-and-park-recycle-their-nodes/` builds its fixture on the fixed-region heap with `--debug-heap` and prints the allocation difference between N = 300 parks and N = 0. Goldens recorded from this head after reading the kept sandbox (`run/stdout.raw`):

| Probe | Before | After |
| --- | --- | --- |
| cli case, park, fixed-heap allocations beyond N = 0 | 300 (12 → 312, `case-before.txt`) | **1** (the first token) |
| `repro-park`, fixed-heap, N = 0 → N = 300 (`repro-before.txt` → `repro-after.txt`) | 6 → 306 | **6 → 7** |
| `repro-park`, shim mallocs (`repro-before.txt` → `repro-after.txt`) | 7 → 307 | **7 → 8** |
| `scripts/bench/async-chain.yo` mode `pingpong`, mallocs/iter (`mallocs-before.tsv` → `mallocs-after.tsv`) | 2.00 | **0.00** |
| `scripts/bench/async-chain.yo` mode `mutex`, mallocs/iter (`mallocs-before.tsv` → `mallocs-after.tsv`) | 2.00 | **0.00** |

Instructions per iteration, callgrind, N = 100,000 (`bench-before.txt` → `bench-after.txt`): `pingpong` 3,078 → **2,852**, `mutex` 3,734 → **3,484**. `timeout` 1,661 → 1,506 is the timer-node fix, and `chain`/`select`/`spawn` are unchanged.

The cli case is green on this head (`gate-g1/status`: `PASS 6`, the case among the six), and the ASan runs of `tests/async/channel.test.yo` (21/21), `tests/async/mutex.test.yo` (11/11), `tests/async/mutex-threads.test.yo` (3/3), `tests/async/combinators.test.yo` (76/76) and `tests/async-await.test.yo` (290/290) report no leak (`gate-g1/status`, 21 files, 2,048 tests, 0 LSan reports).
