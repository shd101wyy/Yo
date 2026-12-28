# A `test` whose body is a function literal passes without running

**Severity:** S2 — a test that would fail is reported as passed, with no diagnostic.

**Status:** fixed in v0.2.96: the body of a `test` has type `unit`, and any other is E0601 in `yo check` and in `yo test`
(`src/evaluator/test-body.yo`): a function, a name, a future nothing awaits, a `Result` nothing reads. The rule holds in
an imported module and in an arm of a `cond` that is not taken, there by the written form alone (`reject_idle_tests`).
`test("…", ())` stays right. Test: `tests/cli-cases/test-a-function-as-the-body-is-an-error`.

**Found:** 2026-12-23 by the `emitter-s1` lane; run on a compiler built from develop.

## Reproducer

```yo
{ assert } :: import("std/assert");
test("a function literal as the body", (fn() -> unit)(assert(false, "never reached")));
test(
  "a function literal with the task's Io",
  (fn(io : Io) -> unit)({
    assert(false, "never reached");
  })
);
```

`yo test` prints:

```
  ✓ a function literal as the body
  ✓ a function literal with the task's Io
2 passed
```

Both must fail, or the file must be rejected. The body of a `test` is a block (`test("…", { … })`), which has `io` in scope.
Nobody calls a function value written there, so its statements never run. No test in the tree was written this way on
2026-12-23; #2818 (v0.2.97) landed five in `tests/internal/toolchain.test.yo`.

## Cause

`test_harness_program` (`src/cli.yo`) puts the second argument where a statement goes in the generated `main`, and a
statement that is a function value does nothing.

## Fix

The written form is judged before anything is evaluated: a function literal, a bare name and a member are refused for
every `test` among a module's forms. The type is judged where the body is evaluated: in the trial that `yo check` makes,
and in the `main` of the runner's batch, for a body the trial could not evaluate.
