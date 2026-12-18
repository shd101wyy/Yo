# An unproven call to a `requires` that cannot run is told its runtime assert stays

**Severity:** S2 — in a `verify+` module a call whose callee's `requires` cannot run (it calls a `logic` function or quantifies) passes with "the runtime assert stays" when the solver cannot prove it, and nothing checks that precondition at run time.

Found 2026-12-16 by lane `v90-seb` (DEFAULT_ON_VERIFICATION SE Generation B), on develop `e30f2e4ba` with
`yo 0.2.89` and Z3 5.1.0.

## Reproducer

```yo
pragma(Pragma.VerifyOrAssert);

count :: logic(
  (fn(n : u32, decreases(n)) -> u32)(
    cond(
      (n == u32(0)) => u32(0),
      true => (count(n - u32(1)) + u32(1))
    )
  )
);

callee :: (fn(n : u32, requires(count(n) == n)) -> u32)(n);

caller :: (fn(n : u32) -> u32)(callee(n));
```

`yo check tmp/fixme.yo --std-path ./std` (with the pinned Z3) exits 0 and prints:

```text
           (verify+ fallback: the runtime assert stays)
  ok       logic@fixme.yo:3 [verify+] — 1 obligation(s) proved
  unproven  fn@fixme.yo:13 [verify+]
    fn@fixme.yo:13/requires#0: UNPROVEN  unknown: rlimit exhausted (100000031 of 100000000)
```

## Root cause

`verify_report_is_degraded` (`src/verifier/driver.yo`) prints the fallback note for every `unproven`
report in a `verify+` module that is not a failure. The obligation here is the caller's discharge of the
callee's `requires#0`, and that clause calls a `logic` function, so the wrapper splices no entry assert
for it (`VerifyTask.requires_enforced` is false for it; FORMAL_VERIFICATION, "Modes": "A clause that cannot
run is proof-only in every mode"). The proof has no run-time check to fall back to, so the note is false
and the call passes unchecked.

D14 item 2a ("no fallback, no pass", SE Generation B, `VerifyFnReport.no_fallback`) makes a `law`, a
`lemma`, a recursive `logic` function's termination and an own `ensures` that cannot run fail unless
proved. Its list does not name a caller's obligation for a callee's `requires` that cannot run, nor a
trait-variance obligation (`impl-variance@…`), which no code runs either. The same principle covers both;
widening the list is the decision recorded as a DESIGN QUESTION in the lane record
(`~/Workspace/Yo-wt/v0273/lanes/v90-seb.md`).

## Fix direction

Mark the call-site obligation with whether the callee's clause is enforced (the callee task's
`requires_enforced`, or `requires_is_runtime_checkable` at the call), carry it to `VerifyFnObligation`, and
let `_mark_no_fallback` name it (`requires#N@row:col`), so the report fails instead of degrading. The test:
this reproducer as a `tests/spec/fixtures/negative/` fixture at a small budget in
`tests/internal/verifier-law.test.yo`, whose report must fail and not be degraded.

## Fix

Fixed 2026-12-16 by lane `v91-d14w` (v0.2.91), the widening of D14 item 2a that
`DEFAULT_ON_VERIFICATION.D17` records. Each call-site `requires#N` obligation carries
`VcObligation.no_fallback` = `requires#N@row:col` when nothing checks the clause at the callee's entry
(`_callee_requires_without_check` in `src/verifier/vc.yo`: the callee is a `lemma`, or the clause is not
`requires_is_runtime_checkable`, the test the callee's wrapper splices by). `_mark_no_fallback`
(`src/verifier/driver.yo`) names the first such obligation that is not proved, so the report fails in
every proving mode instead of degrading. A caller whose body the walk cannot enter owes the same calls
(`unwalked_call_without_check`), the parity an `ensures#N` that cannot run has. The same PR fails an
unproven `impl-variance@` report (`variance`) and a coroutine's `yields`/`completes` clause that cannot
run (`yields#N`, `completes#N`), now accepted in `verify+` too.

Tests: `tests/internal/verifier-law.test.yo`, the four "no fallback (D17)" tests, over
`tests/spec/fixtures/negative/no-fallback-call-requires-cannot-run.yo` (this reproducer as `caller`),
`no-fallback-trait-variance-unproven.yo`, `no-fallback-coro-step-clause-unproven.yo` and
`coro-accepts-cannot-run-verify-plus.yo`.
