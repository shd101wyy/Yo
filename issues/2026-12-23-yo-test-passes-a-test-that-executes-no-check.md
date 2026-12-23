# `yo test` passes a test that executes no check

**Severity:** S3 — a quality gap in the test loop: a test with no `assert`, and a test whose only `assert` is on a branch that never runs, are both reported with a tick and counted as passed. An agent that must turn a red suite green can do it with a test that cannot fail, and nothing in the output distinguishes it.

**Status:** OPEN. Found 2026-12-23 (`plans/backlog/BLOOD_ADOPTION_CANDIDATES.md` §5.2, BL2, and §8 F4; probe `p10`). Blood lints both shapes (`AssertlessTest`, `ConditionalAssert`). It is the per-test instance of RV-6, "no green without coverage" (`plans/backlog/AGENT_ONLY_POSITION.md` §3.1).

## Reproducer

`issues/repros/2026-12-23-yo-test-passes-a-test-that-executes-no-check.test.yo`:

```yo
{ assert } :: import("std/assert");

double :: (fn(x : i32) -> i32)(x + x);

// A test that cannot fail.
test("doubles without checking", {
  y := double(i32(2));
  _ := y;
});

// A test whose only check is on a branch that is never taken.
test("checks only on a branch that is never taken", {
  y := double(i32(2));
  if(y > i32(100), assert(y == i32(4), "never reached"));
});

test("checks", {
  assert(double(i32(2)) == i32(4), "2 + 2");
});
```

## Output

A stage 1 of develop (reports `yo 0.2.92`), std of `825a73e626`, clang, 2026-12-23 (`yo test <file> -v --parallel 1`):

```text
  ✓ doubles without checking
  ✓ checks only on a branch that is never taken
  ✓ checks

Test Summary
─────────────────────────────────
3 passed
3 total
```

rc 0. Expected: the first two are told apart from the third.

## Root cause

A test passes when its body returns without a panic. Nothing counts what the body checked, so "ran to the end" and "ran to the end having asserted something" are one outcome. (Read from the behaviour; the runner was not instrumented.)

## Fix direction

Count at run time, which is exact and needs no analysis of the body:

- The test build keeps one counter per test, raised by each executed call of the `assert` family in `std/assert` and by each contract clause that runs.
- A test that returns with the counter at zero is reported as `passed, checked nothing` in the human output, with its own status in `--json`, and the run's exit code is 1.
- A test whose point is that a call does not trap says so in one line a reviewer can read, `assert(true, "runs to the end")`.

A census comes first: how many tests of `tests/` and `std/` end at zero today. Each is then given a check or its line. The same counter serves `yo test --props` (VERDICTS-128, step 3): a property for which no generated input met `requires` has also checked nothing.

## Test

Lands with the fix: a CLI case on the repro, whose golden shows two tests reported as having checked nothing and exit code 1. The repro under `issues/repros/` is the failing case until then.
