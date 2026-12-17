# Does a panic in a thread end the process, or propagate at the join?

**Kind:** design question — an open decision, not a defect. Two documents of the tree answer it in opposite ways.

Touches: ERRORS_AS_VALUES.ensures-every-return, ERRORS_AS_VALUES.no-handlers

**Status:** DECIDED 2026-12-17 by [VERDICTS-121](../../plans/verdicts/VERDICTS-121.md) (adopted by the coordinator under the maintainer's standing delegation to Fable): option 1, a panic ends the process in every thread and task. Landed in v0.2.91: `plans/backlog/BORROW_CHECKER_COMPLETENESS.md` P6 corrected, the two "(it unwound)" arms of `std/thread.yo` are internal-error messages, the stale "an effect handler unwound it" comments in `std/async/index.yo` are fixed, the manual pages say it, the registry row is `ERRORS_AS_VALUES.panic-ends-the-process`, and its check is `tests/cli-cases/a-panic-in-a-spawned-thread-ends-the-process`. Originally: surfaced 2026-12-17 by the Hylo study (`plans/backlog/HYLO_ADOPTION_CANDIDATES.md` §6 Q2, §3.3 H5) and the Austral study (`plans/backlog/AUSTRAL_ADOPTION_CANDIDATES.md` §5.4, AU22, §9 F5).

## The conflict

- `plans/backlog/BORROW_CHECKER_COMPLETENESS.md` line 138, row **P6** (scoped threads, approved 2026-11-07, not built): "Panics in a scoped thread propagate at the join (Rust's rule)". `plans/verdicts/VERDICTS-31.md` line 125 carries the same sentence.
- `docs/en-US/ERROR_HANDLING.md` line 273: "A panic is not an exit to a caller: it ends the process." Behind it, `ERRORS_AS_VALUES` E-5: "a function leaves only through its own `return`", so its `ensures` covers every value a caller receives.

A panic that "propagates at the join" is a non-local exit: `scope(...)` would return, or itself panic, in the parent's frame after the child died, which is the exit E-5 removed. "Ends the process" is a different sentence about the same event.

## What the tree does today

Std still carries the vocabulary of the first reading: `Thread.join` (`std/thread.yo:168-173`) and `spawn_blocking` (`std/thread.yo:486`) answer a missing result with `__yo_panic("… the thread body produced no value (it unwound)")`. There is no unwinding in the language (`unwind` was deleted in v0.2.86), so that branch is either dead or describes a runtime behaviour that the manual does not.

Probe (this lane, tree binary `yo 0.2.89`, 2026-12-17, compiled and run): `tmp/thread_panic.yo`:

```yo
{ println } :: import("std/fmt");
{ Thread } :: import("std/thread");
{ panic } :: import("std/assert");

main :: (fn() -> unit)({
  t := Thread(unit).spawn(io => {
    panic("boom in a spawned thread");
  });
  t.join();
  println("main continued after the panicking thread was joined");
});
export(main);
```

```text
boom in a spawned thread (at tmp/thread_panic.yo:7:5)
rc=134
```

The process ends with SIGABRT (rc 134) and `main` never reaches its last line: the runtime already implements option 1, and a panicking thread is never joined as a value. So "it unwound" in `Thread.join` is dead text, and P6's sentence describes a behaviour the runtime does not have.

## Why the answer matters

- **P6 (scoped threads)** needs a sentence for what `Thread.scope` does when a child panics.
- **H5 (empty a borrowed place and refill it, Hylo study §3.3)** is sound only if no panic between the move and the refill can be observed by a survivor. Rust refuses the pattern for exactly that reason (an unwind passes the hole).
- **N3 (must-consume types, `issues/questions/2026-12-16-should-yo-have-must-consume-linear-types.md`)** needs no panic clause if a panic ends the process.
- **Austral's reason (AU22)** applies unchanged: "Terminating a thread creates the potential for misuse: a programmer could spawn threads, have them crash, and continue running the program, accumulating leaked memory and hanging file handles"; a thread that dies runs no cleanup, so a program that survives it leaks.
- **`ensures` "covers every value a caller receives"** only if nothing is received after a panic.

## Options

1. **A panic in any thread ends the process** (Austral's choice, and the manual's sentence). P6's row is corrected to say so; `scope` then needs no panic rule. A server that wants to survive a bad request isolates work in a process, not a thread.
2. **A panic in a spawned thread is a value at the join** (`join` returns a `Result`, as `std::thread::JoinHandle::join` does). That re-introduces a way out of a frame that E-5 removed, and makes H5 and N3 unsound or conditional.
3. **Per-spawn choice** (a flag at `spawn`). Two rules for one event; every verifier and checker rule above would have to read the flag.

## Recommendation

Option 1: a panic in any thread ends the process.

- Correct the sentence in `plans/backlog/BORROW_CHECKER_COMPLETENESS.md` P6 to "a panic in a scoped thread ends the process", and add the matching line to the thread pages of the manual (`docs/en-US/THREAD_SAFETY.md`; the manual page for `std/thread`).
- Remove the "(it unwound)" branches from `Thread.join` and `spawn_blocking`, which the probe above shows are unreachable today (the runtime ends the process).
- Add a `plans/DECISIONS.tsv` row (`ERRORS_AS_VALUES.panic-ends-the-process`, with a `tests/cli-cases/` case that panics in a spawned thread and expects rc 134 as its check) in the PR that adopts it. The sentence in P6 is the only document that has to change; adopting nothing leaves two designs that cannot both be built.
