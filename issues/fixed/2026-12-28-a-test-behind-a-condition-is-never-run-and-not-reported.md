# A `test` behind a condition is never run, and nothing says so

**Severity:** S2 — a test that would fail is reported by nothing, so the file counts as passed

**Status:** FIXED (v0.2.97).

`yo test` collects the `test(...)` forms at the top level of a file. One in an arm of a module-level `if`, `cond` or
`match` is not collected, also when the condition is true: it is neither run nor counted.

```yo
{ assert } :: import("std/assert");

if(true, {
  test("behind a condition", {
    assert(false, "never reached");
  });
}, ());

test("at the top", {
  assert(true, "ok");
});
```

```text
$ yo test cond.test.yo
  ✓ at the top
1 passed
1 total
```

`yo check` accepts the file and evaluates the body of the arm that is taken, so the test looks alive.

## Cause

`src/test-harness.yo` takes the tests from the module's own list of forms and removes only those from the program it
builds. A `test` that stays inside another form is evaluated for its type and emits nothing.

No file under `tests/` or `std/` has such a test today.

## Fix

Either collect them (the harness has to know the taken arm, which only the evaluator does), or refuse a `test` that is
not a top-level form with a coded error. The second is small: `reject_idle_tests` in `src/evaluator/test-body.yo` already
walks the arms of a module's forms.

`test` in a function body or in another test was lost the same way.

## Resolution

Refused: `reject_idle_tests` (`src/evaluator/test-body.yo`) walks every top-level form and answers E0410 for a `test` anywhere under one, in a taken arm or not. Collecting them instead would make the set of tests depend on what the evaluator folds, which `yo test --list` does not run.

Tests: `tests/cli-cases/test-behind-a-condition-is-an-error`; the `condition` file of `tests/cli-cases/test-a-function-as-the-body-is-an-error` now gets this error.
