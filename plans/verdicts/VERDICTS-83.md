# VERDICTS-83 — the two abort S1s left after #2077: one root cause (an abort does not drop the task's frame), one compiler-only fix with no new extern; v0.2.80 ships with the claim qualified (Fable 5.2, 2026-11-25)

Status: the verdict as delivered. Adoption is the coordinator's and the maintainer's.
Fact base: origin/develop `0d862baec` (#2077), read only. Probes in `v83-probes/` (`MEASURED.txt`, `run.sh`, `run.out`), built with the `q6-abort-uring` worktree's binary (branch head `b52927605`; its `std/` and `src/codegen/` equal develop's). Nothing in a repository or in the lane's worktree was edited. The fix below was tried as a **model**: `proto_r.py` rewrites the emitted C of nine programs. It is not a compiler change and no test suite ran on it.

## 1. Headline

- **Issue 1 (select/timeout) is reachable from safe code on the default Linux backend, with no `abort` call.** `auto` picks io_uring first and falls back to epoll only when the ring cannot be created (`runtime-io-linux.yo:1309`). Probe `p1` has no `pragma(Pragma.AllowUnsafe)`: `select(timeout(reader.read_line(...), d, io), ready, io)` followed by `reader.into_inner()` gets 1,440–1,536 bytes written by the kernel into freed and reused heap (0 on epoll). Claim (S) as worded is false for v0.2.80 unless this is fixed or carved out.
- **Issue 2 (a named pending `IoFuture`) is not reachable from safe code.** A safe file cannot name or pass a raw pointer (`s1`, `s4`), and no std code above `std/sys` binds a started operation to a name (grep census over the 33 single-line `std/sys` operations). It needs an `AllowUnsafe` file calling `std/sys` with a pointer. It does not touch (S).
- **Both have one root cause, and it shows on every backend: an abort does not drop the task's frame.** The locals of an aborted task are dropped when its last handle is released (`p3`: not at the abort, not two loop turns later). So `_Scoped.drop`, the only thing that aborts a combinator's operands, runs after the abort's observer has moved on. On epoll, a `select` task that is aborted while its handle is held keeps running its operands (`p6`: six more ticks). io_uring turns that into a write into freed memory.
- **The fix is the abort walk the AFA plan already describes, done now on today's cells** (§3). It is compiler-only: no new extern, no std change, no seed dependency. The model closes every reproducer: `p1` 1,536 → 0, the lane's `q6h` 6,400 → 0, `timeout` (`p5`) 6,400 → 0, a second window the issue does not list (`p4`, 6,400 → 0), and issue 2's abort path under ASan.
- **v0.2.80: cut it, with (S) qualified by one sentence and both issues listed as known open.** The fix changes when every aborted task's locals are dropped. It needs develop's full battery (IOCP, kqueue, TSan), which a cut-day merge would skip. v0.2.79 has the same hole, so v0.2.80 regresses nothing. The fix is the first PR of v0.2.81.

## 2. Measured

| Probe | Program | Today | With the model |
| --- | --- | --- | --- |
| `p1` (safe) | nested `select(timeout(read_line), ready)`, then the buffer is freed | uring 1,440–1,536 bytes into reused heap; epoll 0 | 0 |
| `p1c` (safe) | the same, one level (`select(read_line, ready)`) | 0: #2077 holds | 0 |
| `lane-q6h` | issue 1's reproducer | uring 6,400; epoll 0 | 0 |
| `p5` | the same with `timeout(read)` | uring 6,400 | 0 |
| `p4` | the holder is aborted while `select` is **joining** the loser it already aborted | uring 6,400 | 0 |
| `p3` (safe) | when is an aborted task's `Drop` local dropped | when the handle is consumed | at the abort |
| `p6` (safe) | abort a task that is a `select`, keep the handle | the operand keeps running, both backends | it stops |
| `lane-q6e` | issue 2's reproducer, ASan | epoll heap-use-after-free WRITE | clean (epoll); lingers (uring) |
| `p7` | issue 2 with no abort: the task finishes, its named recv pending | epoll heap-use-after-free | unchanged |

ASan and LeakSanitizer are clean on the model builds of `p1`, `q6h`, `q6e` and `p3`.

## 3. The design: abort drops the frame, and lingers on what the drop aborted

The invariant #2077 established for the await chain is: *when an abort's observer sees the task terminal, nothing the task started can touch memory any more*. Scoped operands are outside the await chain and are reachable only through the frame's `_Scoped` locals, so the frame must be walked during the abort. Five parts:

1. **The walk.** Once an aborted task's await slot has retired (synchronously in its abort hook, or later in its aborted-entry guard), the task drops its live locals, newest first, **before** it wakes its waiters. Today `<block>_state_dispose_locals` runs at the last release.
2. **The linger.** If a drop in the walk aborts a future that does not retire (`__yo_future_abort` answers false), the walk stops there. The task stays `-4` and continues the walk when that future retires. Locals declared before a lingering child are therefore not dropped while it can still use them.
3. **Aborting an Aborting future answers "not retired".** Today `if (prev < 0) return true` reports a `-4` future as retired.
4. **A join wait added to an Aborting task cannot be cancelled.** One line in `__yo_join_wait_add`. Without it `p4` stays open: `_scoped_join` has taken the handle out of `_Scoped`, so the walk finds nothing, and the join's park cancels at once. Ablation: this line alone closes `p4` and not `q6h`.
5. **A pending `IoFuture` held by a local is aborted by the walk, like the one in the slot.** The adopted lingering rule says "last in-flight operation", not "the slot's operation". This closes issue 2's abort path on every backend.

**Shape for the implementer.** `dispose_locals` sets each local's `__yo_mv_` flag as it drops it and returns early when a drop lingered. That makes it resumable and makes the later dispose call a no-op, with no new "dropped" bit. It must drop newest first; today it emits declaration order. The task needs a pending count (a small gate object whose first field is a future header in state `-2`, so the thread-exit drain can treat it like any queue node). The slot must retire before the walk starts, because the slot's operation may be writing into a local. The model drops all locals at once and uses side tables; it shows the protocol works, not the final code. Sites: `state-machine.yo:1856` (guard), `:2037–2068` (hook), `exprs/async.yo:1552` (dispose), `runtime-core.yo:1337` and `:1505`.

**Why not the lane's scoped wait.** It needs a new extern. `src/` imports `std/http/client`, whose deadline race uses `_scope`, so the seed must carry the symbol before std calls it: two releases. It is also correct only by convention. Every wait in a combinator must list every live scoped child, and so must `_scoped_join`; `p4` is the window the recommendation as written leaves open. The walk gets "every live scoped child" from the frame, by construction. It is also what AFA will do: "a switch on the state that drops the live locals in place and descends into the live child". Fallback if the walk's battery goes red: the scoped wait, Generation A in v0.2.81 and std in v0.2.82.

**Not chosen for v0.2.80.** Removing `unsafe` from the three spawns (a wall on borrowing operands) breaks `timeout(rx.recv(io), …)` for one release. Turning a queued SQE into a NOP narrows the window but leaves io-wq and buffered file reads. Defaulting `auto` to epoll leaves IOCP and costs the ring.

## 4. Decisions

### Issue 1 — aborting a task that awaits `timeout` or `select`

| | Decision | Confidence |
| --- | --- | --- |
| (a) Reach | Safe code reaches it (`p1`). It needs: io_uring (reproduced) or IOCP (by reading: its cancel also answers false); an operand whose operation writes into memory borrowed from **above** the combinator (a `BufReader`, a `&mut` buffer); and an abort of the task around the combinator while that operation is still queued or cannot be taken back. The abort is `JoinHandle.abort()` or, more commonly, an enclosing `select`/`timeout` (`select(timeout(read…), shutdown)`, `timeout(fetch(…))`). Operands that own their buffer (`recv_bytes`) are safe: they linger themselves. A poll-armed socket read is safe in practice under `DEFER_TASKRUN`. Uncommon, timing-dependent, natural code | measured |
| (b) Final design | §3. Parts 1–3 are AFA's abort walk and survive it. AFA-4/6 replaces `_Scoped` with `io.spawn_scoped` children in the frame; the walk must abort each one and the block must linger. That is an **AFA-4 acceptance**, not AFA-8's: add `p1`, `p4`, `p5`, `q6h` to it. Part 4 dies with AFA-8 (the in-place join wait) | 0.8 |
| (c) v0.2.80 | No contained fix exists: std cannot run code during an abort, and the smallest exact compiler change is all of §3. Cut with (S) qualified (§6). Do not land §3 on Tier 1 alone on cut day. If the maintainer wants (S) unqualified instead, slip the cut until §3 is green on develop's battery; it needs no seed either way | 0.7 |
| (d) v0.2.81–82 | §3 as the first v0.2.81 PR. Nothing further before AFA | 0.8 |

### Issue 2 — a pending `IoFuture` dropped with its task

| | Decision | Confidence |
| --- | --- | --- |
| (a) Reach | Not from safe code (`s1`, `s4`, the census). Only an `AllowUnsafe` file that binds a `std/sys` operation to a name and suspends or ends before awaiting it. A named future awaited directly is covered by #2077: the await moves it into the slot | 0.9 |
| (b) Final design | AFA-8, fully: operations become cold, so a named one was never started and a started one exists only in an await slot. Until then a started operation behaves like a spawned task: dropping its handle detaches it, and aborting its owner aborts it (§3 part 5) | 0.85 |
| (c) v0.2.80 | Nothing in code and no change to (S). List it as known open. Amend the issue: reach is `AllowUnsafe` only | 0.9 |
| (d) v0.2.81–82 | §3 part 5 closes the abort path. The finish and scope-end path (`p7`) stays the caller's obligation: say so in `std/sys/future.yo` ("memory given to an operation stays valid until the future is terminal; a dropped pending operation is not cancelled"). AFA-0's grep gate for guard rails 1–2 keeps std clean | 0.7 |

**Rejected for issue 2.** A static rule ("a named `IoFuture` is awaited before its scope ends") does not cover the abort path unless it also forbids a suspension while one is live. It would be a new diagnostic for the unsafe layer that AFA-8 deletes a month later. Cancel-on-drop everywhere cannot linger a scope end, and it silently changes which fire-and-forget operations run.

## 5. PRs and gates

| # | Release | PR | Gate |
| --- | --- | --- | --- |
| 1 | v0.2.80, before the cut | `issues:` only. Issue 1 gains the safe reproducer `p1`, the join window `p4`, "IOCP by reading", and this verdict in place of the scoped-wait recommendation. Issue 2 gains its reach. New S2: "an aborted task's locals are dropped when its last handle is released" (`p3`, `p6`) | `scripts/check-issue-refs.sh`; fmt on the issue files |
| 2 | v0.2.80 notes | (S) with the sentence of §6; the three issues under "Known open issues filed this cycle" | — |
| 3 | v0.2.81, first | `fix(async)`: §3 parts 1–5. `src/codegen/async/runtime-core.yo`, `state-machine.yo`, `src/codegen/exprs/async.yo`; no std change. Tests in `tests/sys/pipe.test.yo` and `socketpair.test.yo`: `q6h`, `p5`, `p4`, `q6e` (ASan), `p1` unsanitized like #2077's pipe case, and `p3`/`p6` as ordering tests. `docs/*/ASYNC_AWAIT.md`: an abort drops the task's locals at the abort | Tier 1: `check ./src`, `compile src/main.yo --skip-c-compiler`, build; `tests/sys/pipe`, `tests/sys/socketpair`, `tests/async/combinators`, `tests/async/join-handle`, `tests/async/sm-ownership`, `tests/async/sm-protocol`, `tests/async/exit-release`, `tests/async/fusion`, `tests/algebraic-effects`, `tests/net/tcp`, `tests/http/http`, each also with `YO_IO_BACKEND=epoll`; the async emit-diff read. **Tier 3 is required before the v0.2.81 cut**: develop's battery green on Windows, macOS, TSan and ASan |
| 4 | v0.2.81–82 (AFA-0) | `docs(plans)`: ALLOCATION_FREE_ASYNC §4 and the AFA-4 row per (b). `std/sys/future.yo` contract text. The guard-rail grep gate in `tree-hygiene` | `check ./std`; `check-issue-refs.sh` |
| 5 | with #3 or after | Issue 1 and the new S2 move to `issues/fixed/`. Issue 2 stays open until AFA-8, with its abort path marked fixed | refs check |

## 6. The sentence for the v0.2.80 notes

> (S) covers what the checker accepts. One runtime exception is open: on Linux's default io_uring backend (and, by reading, Windows IOCP), when a task suspended in `select` or `timeout` is aborted, by `JoinHandle.abort()` or as the losing operand of an enclosing `select`/`timeout`, an operand's read can complete into a borrowed buffer after the abort was observed (`issues/fixed/2026-11-25-aborting-a-task-that-awaits-timeout-or-select-returns-its-join-while-the-operands-read-is-in-flight.md`). `YO_IO_BACKEND=epoll` avoids it. Fixed in v0.2.81.

## 7. Not verified

- The model ran nine programs, not a test suite. Unknown: tests that depend on today's late drop, a `Drop` that re-enters the runtime from inside `abort()`, fused awaits (`ASYNC_AWAIT_SITE_FUSION`), and thread-exit release with a linger pending.
- The model does not have the stop-at-linger order of part 2 or the newest-first drop. Std's three users do not need it today, because their operands borrow from frames above the combinator; AFA-6's frame-bound children will.
- An effect `unwind` also leaves the frame to the last release. It is not an S1 (an unwinding task is running, not suspended) and was not changed; fold it into PR 3 only if it is one emission site.
- No Windows or macOS run. The IOCP verdict is by reading #2077's change.
- The std census is a grep for the 33 single-line `std/sys` operation names and for `IO_*.` calls outside an `await(`, plus `IoFuture` in signatures. It is not a type-level check.

## Adoption (2026-11-25 17:20, coordinator)
ADOPTED: v0.2.80 is cut on schedule with claim (S) qualified by the §6 sentence and the three issues listed as known open. The abort walk (§3 parts 1-5, compiler-only) is the FIRST v0.2.81 PR. It is developed NOW on parked wip/v0281-abort-walk, merges right after the cut, and develop's full battery must be green before the v0.2.81 cut. PRs 1 and 4 (issues; AFA plan edits plus the guard-rail grep gate) land before the cut. Lane abort-walk.
