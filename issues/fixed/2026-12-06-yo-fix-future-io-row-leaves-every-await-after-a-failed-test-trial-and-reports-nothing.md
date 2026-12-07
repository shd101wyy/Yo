# `yo fix --future-io-row` leaves every await after a failed test trial, and reports nothing

**Status: FIXED (2026-12-06).** Fixed in the E-6b lane: the evaluator notes a test whose trial evaluation
failed, and the tool reports the test with the error and exits non-zero.

**Severity:** S3 — the migration silently skips every two-argument await and spawn written after the first error of a test body's trial evaluation, so a swept test file still spells `a.await(f, io)`; the tool exits 0 and prints no site, and nothing fails until E-6c makes the second argument an error.

Filed 2026-12-06 by lane v85-e6b (ERRORS_AS_VALUES E-6b). After its sweep
`tests/async/join-handle.test.yo` still spelled twelve two-argument awaits in
three tests and one helper, all after one line of each body; a census of the
swept tree found the same shape in `tests/sys/wasi-unsupported-ops.test.yo`
(15), `tests/async/combinators.test.yo` (21) and others.

## Reproducer

`issues/repros/2026-12-06-yo-fix-future-io-row-leaves-every-await-after-a-failed-test-trial-and-reports-nothing.yo`:

```yo
{ sleep } :: import("std/time/sleep");
{ Duration } :: import("std/time/duration");
tick :: (fn(io : Io) -> Impl(Future(u64, Io)))(
  io.async((io : Io) => {
    io.await(sleep(Duration.from_millis(i64(1)), io), io);
    u64(1)
  })
);
test("a body whose trial evaluation fails", {
  a := io.await(tick(io), io);
  _ := no_such_function();
  b := io.await(tick(io), io);
  _h := io.spawn(tick(io), io);
  _ := (a + b);
});
```

```bash
yo fix issues/repros/<this file>.yo --future-io-row --std-path ./std
```

With the v0.2.84 seed and with a stage 1 of `ff6cb6be8` the tool prints, with rc=0:

```text
fix: future-io-row: made 3 edit(s) in 1 file(s)
```

The three edits are `tick`'s row, its inner await and `a := io.await(tick(io))`.
The await and the spawn after `no_such_function()` keep their second argument,
and no site is reported.

## Cause

The tool's header (`src/fix-future-io-row.yo`) states the contract: "A site
the rewrite cannot place is reported with its position and left as it is; the
run then exits non-zero", and "The evaluator finds the sites while the files
are evaluated". A `test(...)` body is trial-evaluated so that obvious mistakes
surface early, and that trial swallows its first error on purpose
(`_trial_eval_test_body`, `src/evaluator/exprs/test.yo`: the trial "takes a
different generic-inference path than the real `main` wrapper, so it has known
FALSE POSITIVES"). The evaluation stops at the error, so no call after it is
evaluated, none is recorded as a site, and the tool neither rewrites nor
reports them. `yo check` has the same hole and says so ("`yo check` on a
`.test.yo` reports evaluator OK for a body containing an undefined name");
`--test-bodies` makes it fatal there. The tool had no such switch.

## Expected

A test whose trial evaluation failed is reported with its position and the
error, and the run exits non-zero, so a tree that the sweep claims is migrated
is migrated.

## Fix

When the tool records, `_trial_eval_test_body` notes a test whose trial returned
an error (`record_future_io_row_trial_failure`, `src/expr-info.yo`) with the
test's position, its name and the error's text, and forgets the note when a later
evaluation of the same test succeeds. `yo fix --future-io-row` reports each noted
test in a file it was given:

```text
fix: future-io-row: <file>:<row>:<column>: the trial evaluation of test <name> fails here (<error>); nothing after that point is evaluated, so an await or spawn there is left as it is; rewrite it by hand
```

The run still rewrites the sites it evaluated before the error, then exits non-zero. The tool does not
rewrite the calls after the error: their bundles' types are unknown until the test is evaluated, and a
trial that fails is often a false positive the test runner compiles fine.

## Verification

`tests/cli-cases/fix-future-io-row-reports-a-test-body-whose-trial-evaluation-fails` pins the fixed
behaviour: the test is reported, the three sites before its error are rewritten, the await and the spawn
after it keep their second argument, and the run exits non-zero. With the stage 1 built from `802d043eb`:
rc 1, `the trial evaluation of test "a body whose trial evaluation fails" fails here (Variable
"no_such_function" not found.); nothing after that point is evaluated, so an await or spawn there is
left as it is; rewrite it by hand`, `made 3 edit(s) in 1 file(s)`.

Before the fix, with a stage 1 of `ff6cb6be8` (the tool without this report), the same fixture gives
"made 3 edit(s) in 1 file(s)", rc 0, and no report.
