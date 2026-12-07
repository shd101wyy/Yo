# The trial evaluation of a test body fails on code the test batch compiles

**Severity:** S3 — the compile-time trial evaluation of 18 test bodies in 11 files stops at an error those bodies do not have when `yo test` compiles them, so nothing after that point is seen at compile time, and `yo fix --future-io-row` reports each as needing a hand edit where there is nothing to edit.

Filed 2026-12-07 by lane v85-e6b (ERRORS_AS_VALUES E-6b). The lane gave
`yo fix --future-io-row` a report for a test whose trial evaluation fails
(`issues/fixed/2026-12-06-yo-fix-future-io-row-leaves-every-await-after-a-failed-test-trial-and-reports-nothing.md`),
and that report, run with the stage 1 built from `802d043eb`, named these 18
tests. Every one of them passes under `yo test`.

## Symptom

```bash
yo fix tests/sync/cell.test.yo --future-io-row --std-path ./std --dry-run
```

```text
fix: future-io-row: tests/sync/cell.test.yo:74:0: the trial evaluation of test "a Cell counter shared by tasks across an await" fails here (No method "join" on JoinHandle(T): the type has no field or method with that name.); nothing after that point is evaluated, so an await or spawn there is left as it is; rewrite it by hand
fix: future-io-row: would make 0 edit(s) in 0 file(s)
yo: error: fix: future-io-row: 1 site(s) need a hand edit; see above
```

rc=1. The body at `tests/sync/cell.test.yo:74` awaits `h1.join(io)` and
`h2.join(io)` on two `JoinHandle(T)`s; in the test batch that compiles and
runs:

```bash
yo test tests/sync/cell.test.yo --std-path ./std --parallel 1
```

```text
Test Summary
─────────────────────────────────
10 passed
10 total
```

## The 18, as one run reports them

`yo fix <252 test files> --future-io-row --std-path ./std` with the same
binary (the files that evaluate; `std` and `src` make 0 edits):

| Where | Test | The trial's error (first line) |
| --- | --- | --- |
| `tests/async/join-handle.test.yo:259` | a handle moved into join cannot be used after it | `comptime_expect_error: the expression raised an error, but not the expected one.` |
| `tests/async/join-handle.test.yo:228` | a second await of a JoinHandle is E0901 | same |
| `tests/async/join-handle.test.yo:188` | aborting a task leaves a task it joins running | `No method "join" on JoinHandle(T): the type has no field or method with that name.` |
| `tests/async/join-handle.test.yo:282` | awaiting a handle moves a move-only result out; a dropped handle releases an unread one | same |
| `tests/sync/cell.test.yo:74` | a Cell counter shared by tasks across an await | same |
| `tests/async-await.test.yo:8074` | a borrowing future's io.await takes a bundle that is a place (§3.13 A2) | `comptime_expect_error: …` |
| `tests/async/combinators.test.yo:1102` | A4: two operands of one combinator may not lend overlapping places with a &mut side (decision 38 B) | `comptime_expect_error: …` |
| `tests/global-lend.test.yo:234` | a structural clone() of a mut global is exempt from E0916 | `Cannot lend `_gl_mstr` to `_gl_mstr.clone` (the receiver of a `self : &Self` method) …` (E0916) |
| `tests/dyn.test.yo:686` | Dyn: upcast of an AnyError to its Display supertrait | `Type _UpErr does not implement the trait (source : fn(self : &Self : (Display)) -> …) required by Dyn(Display, …)` |
| `tests/cross-thread-wake.test.yo:214` | a waker clone released on a worker thread leaves the owner's handle able to wake the park | `Cannot initialize a variable that is defined outside the while loop.` |
| `tests/cross-thread-wake.test.yo:240` | the last of two waker handles, released on a worker after its wake, resumes the park | same |
| `tests/cross-thread-wake.test.yo:196` | spawn_blocking from a task on a spawned thread, 2000 times: each loop outlives the release posted into it | `This closure runs on another thread (it is bound to a Send closure type) but calls 'spawn_blocking', …` |
| `tests/thread-pool.test.yo:37` | ThreadPool spawn with i32 capture | `This closure runs on another thread … but calls 'assert', which has a body that was never evaluated (a forward reference?)` |
| `tests/thread-pool.test.yo:164` | ThreadPool tasks of several async shapes in one program | same |
| `tests/thread-pool.test.yo:107` | ThreadPool shared with another OS thread that submits into it | `This closure runs on another thread … but calls 'spawn', which calls '_count_task_in', …` |
| `tests/thread-pool.test.yo:238` | a task may spawn on its own pool: the nested task runs and join_all returns | same |
| `tests/thread-pool.test.yo:263` | a second pool submitting concurrently cannot make join_all return early | same |
| `tests/parallelism-soundness.test.yo:651` | D1 canary: a thread may call std/log, whose globals are std's audited base | `This closure runs on another thread … but calls '(log.debug)', …` |

The five `join` and `comptime_expect_error` reports of `join-handle.test.yo`
(four) and `sync/cell.test.yo` (one) reproduce with the file alone. The other
thirteen appear only when other files are evaluated first in the same
session: alone, `yo fix tests/thread-pool.test.yo --future-io-row --std-path
./std --dry-run` prints only `would make 0 edit(s) in 0 file(s)`.

## What is known, and what is not

The trial is `_trial_eval_test_body` (`src/evaluator/exprs/test.yo`): it
evaluates the body with `evaluate_expression_guarded` and swallows the error
by design. The report only repeats that error. The errors are of five kinds:
a method of `JoinHandle(T)` not found, a nested `comptime_expect_error` that
sees another error, a lend of a `mut` global that the batch accepts, a
`Dyn` upcast whose trait is not found, and the `Send`-closure check meeting a
body that was never evaluated.

Not determined: why each fails in the trial and not in the batch, and whether
the v0.2.84 seed's trial fails the same way (it has no report; not run).

## Test

`yo fix tests/sync/cell.test.yo --future-io-row --std-path ./std --dry-run`
exits 0 and prints only `fix: future-io-row: would make 0 edit(s) in 0
file(s)`: the trial of "a Cell counter shared by tasks across an await"
resolves `h.join(io)`. The other 17 follow in the same way.
