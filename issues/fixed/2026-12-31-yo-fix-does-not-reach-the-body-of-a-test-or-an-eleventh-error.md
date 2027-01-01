# `yo fix` does not reach the body of a test, or an eleventh error

**Severity:** S3

`yo fix` leaves work that it could do:

- An error in the body of a `test(...)` is not repaired. `yo fix` says "no repairs applied" with exit code 0, and `yo test` then refuses the file.
- An error that stops the evaluation is repaired once a pass, and there were ten passes. A file with more of them needed several runs.

It also repaired what is meant to be wrong: the binding in `comptime_expect_error((fn() -> unit)({ x := i32(1); x = i32(2); }), "Cannot assign")` got its `mut`.

## Root cause

`evaluate_test` swallows what the trial of the body raises, because the trial and the test's own compile differ in a few places. The pass loop of `run_fix` stopped at ten. The recording of E0917 (`binding_require_mut`) did not ask whether the error was wanted.

## Fix

- The trial of a test's body gives its error to `collect_repairs` (`src/diagnostics.yo`), which records it when it has a repair. An error without one is still the test's own compile's to judge.
- `run_fix` goes on as long as a pass gives a file a text that no pass has read before.
- `comptime_expect_error` switches the recording off for its argument.

Test: `tests/cli-cases/fix-reaches-every-site`.
