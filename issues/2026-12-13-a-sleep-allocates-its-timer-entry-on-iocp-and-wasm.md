# A `sleep` allocates its timer entry on IOCP and on wasm

**Severity:** S3 — AFA-9a makes a `sleep` cost no heap call on Linux and macOS, and leaves it at one `malloc` and one `free` per call on Windows and on wasm, so the plan's "0 mallocs per executor operation" holds on two of the five runtimes.

**Status:** OPEN. Found 2026-12-13 by lane `v0289/afa9a` while reading the timer code for AFA-9a. [`VERDICTS-119`](../plans/verdicts/VERDICTS-119-afa9.md), which scoped AFA-9a, names the Linux and macOS copies only (its F8), and its authors had no Windows or wasm box.

## Symptom

Read from the source; not run (no Windows or wasm box on the lane). `tests/cli-cases/afa9a-sleep-and-park-recycle-their-nodes/fixture/main.yo` runs 300 sleeps in a task and the case prints what the loop allocated on the fixed-region heap. On Linux it prints `sleep: 300 sleeps take 3 allocation(s) beyond N=0` since AFA-9a. On Windows and on wasm the source says it would print about 301: one timer entry per sleep, and the continuation that resumes the task once.

The same holds for `std/async`'s `timeout`, whose deadline is a `sleep`.

## Root cause

Every runtime keeps its timers as a node per timer, and three of the four implementations malloc the node:

- Linux, `__yo_timer_arm` (`src/codegen/async/runtime-io-linux.yo`): `__yo_rc_alloc(sizeof(__yo_timer_t))`. Recycled since AFA-9a.
- macOS, `__yo_timer_arm` (`src/codegen/async/runtime-io-macos.yo`): the same. Recycled since AFA-9a.
- IOCP, `__yo_win_timer_add` (`src/codegen/async/runtime-io-windows.yo`): `__yo_malloc(sizeof(__yo_win_timer_entry_t))` for every timer. `__yo_win_timer_cancel`, `__yo_win_timer_process_due` and the cleanup's timer loop free it with `__yo_free`.
- wasm, `__yo_wasm_timer_add` (`src/codegen/async/runtime-io-wasm.yo`): `__yo_malloc(sizeof(__yo_wasm_timer_entry_t))` for every timer, freed the same way in its cancel, its due pass and its cleanup.

The IOCP and wasm lists are sorted linked lists, so they have no heap array to grow; the node itself is the whole registration. The Windows file already has one node pool beside them, `__yo_win_ov_free_list` for `__yo_win_overlapped_t`.

## Fix (not in this PR)

The free list AFA-9a gives the other two runtimes, in both places: a `__declspec(thread)` (wasm: `_Thread_local`) head, taken in `*_timer_add` and given back in the cancel, the due pass and the cleanup's timer loop, drained at the end of that cleanup. Both entries carry a `next` field of their own, so they need no overlay. About 12 lines each.

It is left out of the AFA-9a PR because the verdict names the Linux and macOS copies, the lane cannot run either runtime, and the coordinator decides whether it goes in before or after v0.2.89's merge. When it lands, the case above is its test on both legs, and the last sentence of "AFA-9, measured" in `plans/backlog/ALLOCATION_FREE_ASYNC.md` goes with it.
