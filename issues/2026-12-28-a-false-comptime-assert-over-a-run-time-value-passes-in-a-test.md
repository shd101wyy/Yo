# A false `comptime_assert` over a run-time value passes in a test

**Severity:** S2 — a check that somebody wrote is dropped without a message, and the test is green.

**Status:** open. **Found:** 2026-12-28, while the release notes of v0.2.96 were written.

## Reproducer

```yo
{ assert } :: import("std/assert");
test("t", {
  x := runtime(i32(1));
  comptime_assert(x == i32(2));
  assert(x == i32(1), "the value itself");
});
```

`yo test` prints `1 passed`. `comptime_assert((x + i32(1)) == i32(3))` and an assert over the result of a run-time call
pass in the same way.

## What was tried

`_run_undecided_condition` (`src/evaluator/builtins/comptime-assert.yo`) answers `.Ok` when the condition has no value. A
first fix made that an error when `ctx.is_evaluating_function_body_or_async_block` is a `TestBlock`. With it, all forms
above still pass, inside `comptime_expect_error(...)` and outside, so that branch is not reached; why was not looked into.
The fix was taken out again.

## Expected

An error in a `test` block that names the run-time value and says to use `assert`. The manual (CTFE, both languages) says
today that such a condition is not checked; it changes with the fix.
