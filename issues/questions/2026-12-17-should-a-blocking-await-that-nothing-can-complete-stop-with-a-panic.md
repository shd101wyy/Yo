# Should a blocking `io.await` that nothing can complete stop with a panic?

**Status:** DECIDED 2027-01-01 for a target with no loop of its own (VERDICTS-140 §B.3): there it is a panic. The native half is still OPEN, with the recommendation below. Raised 2026-12-17 (`plans/backlog/SILK_ADOPTION_CANDIDATES.md` §8 F3 and SK6, probe `p9`). Silk raises `StalledError` when the root is unfinished, no task is ready and no timer is pending; Go reports the same state as "all goroutines are asleep".

## Observation

```yo
{ println } :: import("std/fmt");
{ Channel } :: import("std/async/channel");

main :: (fn(io : Io) -> unit)({
  ch := Channel(i32).new(usize(1));
  // Nobody ever sends: no task is ready, no timer or I/O is pending.
  v := io.await(ch.recv(io));
  match(v, .Some(x) => println(`${x}`), .None => println("closed"));
});
export(main);
```

Compiled and run (v0.2.89 seed, then the v0.2.91 chain's stage 1):

```
$ yo compile tmp/fixme.yo --std-path ./std -o fixme && timeout 10 ./fixme
$ echo $?
124
```

No output, and the process is not idle: `time` shows 9.99 s of user CPU in 10.00 s wall, so it spins at 100 % of a core until killed.

## Why it is a question and not only a bug

The runtime already has the detector for the same state, in the loops that drive the main future and `wait_all`; the loop behind a blocking `io.await` does not use it (the spin is measured, the path is read from the code):

- `__yo_async_report_wake_deadlock` (`src/codegen/async/runtime-core.yo:1237`) prints `panic: every async task is parked on a waker that nothing can fire (...)`; it is called by the main-future loop (`runtime-core.yo:662`), by `wait_all` (`:713`), and by `__yo_async_poll_step_live` (`:582`), which returned false when nothing can change.
- `IoVTable.run_until`, the entry of a blocking `io.await` from a sync context such as `main` (`__yo_io_run_until`, `runtime-core.yo:2057`), is `while (state is not terminal) __yo_async_poll_step();`. It neither asks `poll_step_live` nor reports, so the stalled state spins. `__yo_async_poll_step_live` was dead (no caller in the tree) and was removed in v0.2.91 (the integration chain's row 16, `v0291/dead-code`).

Wiring the detector in is small, but it fixes a policy: a stalled blocking await becomes a panic (rc 134) in every build, and the premise "nothing else can wake this loop" must hold. The detector's own guard covers a blocking call in flight, a cross-thread wake and a foreign wake (`__yo_async_foreign_wake_possible`); a program that waits on a wake delivered by a C library callback outside those is the case to check.

Options:

1. Bring back a live-step check (`__yo_async_poll_step_live`, removed as dead in v0.2.91) and use it in `__yo_io_run_until` and `JoinHandle.await`'s sync path: the existing panic text, always on.
2. As 1, but only under `YO_ASYNC_STRICT=1` (what `yo test` sets), the study's first step; a plain program keeps spinning.
3. Leave it; document that a stalled await never returns.

## Recommendation

Option 1. The report already exists and is already trusted in the main-future loop; a spin at full CPU with no message is strictly worse than a panic, and the report names the number of live wakers. Do it with a test that runs `p9` and expects the panic line and rc 134 (a CLI case), plus a case where a spawned task sends after a delay, to pin that a pending timer is not a stall. Naming the waiting tasks (the study's SK6 wish) is separate and waits for EX-3 (`std/io/sim`).

## Verdict

Decided 2027-01-01 for one case
([`VERDICTS-140`](../../plans/verdicts/VERDICTS-140-wasm-without-emscripten-and-the-floor.md) §B.3, adopted by the
maintainer; registry row `VERDICTS-140.loader`). On `wasm32-unknown-unknown` the browser's event loop is the only
loop, and a wasm call cannot block it. So a wait in a synchronous context that only the host can end is a
**panic** whose message says so; a wait that finishes without the host (a task that only yields) works. It is
built with phase FA of [`FREESTANDING`](../../plans/backlog/FREESTANDING.md).

That is option 1's policy for the one target where a spin could never end. The native runtimes are not ruled on
here: for them the question stays open with the recommendation above.
