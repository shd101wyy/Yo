# `yo check` drops the rest of a test body after an error and says nothing

**Severity:** S2 — `yo check` evaluates each `test(...)` body, and when it meets an error there it drops the
error and everything after it in that body, prints `evaluator OK` and exits 0. A test file can be arbitrarily
wrong and pass, and a sweep that runs `check` over test files counts bodies as judged that nobody judged.

## Reproducer

`bad.test.yo`:

```yo ignore
test("a name that nothing defines", {
  undefined_name();
  (x : i32) = "not a number";
});
```

```bash
yo check bad.test.yo; echo "rc=$?"
```

```text
check: parsing bad.test.yo
check: parsed 2 top-level exprs
check: invoking evaluate_anonymous_module_begin_exprs
check: bad.test.yo — evaluator OK
rc=0
```

`yo check bad.test.yo --test-bodies` refuses it (E0401 at `undefined_name`). v0.2.96 and develop of 2026-12-31 do
the same.

## Cause

`_trial_eval_test_body` (`src/evaluator/exprs/test.yo`) evaluates the body under a guard and returns `.Ok(())` when the
guard caught an error. The swallow is on purpose: the trial takes another way through generic inference than the `main`
that `yo test` compiles, so some right bodies fail in it
(`2026-12-07-the-trial-evaluation-of-a-test-body-fails-on-code-the-test-batch-compiles.md` lists 18). What is wrong is
the silence. The borrow checker's findings for the body are dropped with the error (`drop_unanswered_since`,
`drop_no_verdict_since`), so the body has no verdict of either checker, and the command says "OK".

It hid real failures on the day it was filed: four sweeps of the language tests with `check`, made to learn whether the
loan-facts pass alone gives a verdict on every body, reported bodies as judged that had been dropped.

## Proposal

Count the bodies that the guard dropped, and say so at the end of the run, on the line that already says how many files
passed:

```text
check: 2 test bodies in 1 file were not judged past an error that their trial evaluation met; `yo test` compiles them,
and `yo check --test-bodies` shows the errors
```

- The exit code stays 0: with the known false alarms an error would refuse right files. The number is on the output, so a
  reader, a script and a language model see that "OK" does not cover these bodies.
- `yo compile` and `yo build` say nothing: a test body is not part of what they make.
- One counter beside `g_strict_test_bodies`, raised where the guard returns `.None`, read by `run_check`. The goldens of
  the CLI cases that check a test file with such a body change by one line.
- When the 18 false alarms are repaired, `--test-bodies` becomes the default and the option goes.

## Test

A CLI case with the reproducer: today's golden would say `evaluator OK` alone; the repaired one has the count.
