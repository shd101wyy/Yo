# A false `comptime_assert` over a run-time value passes in a test

**Severity:** S2 — a check that somebody wrote is dropped without a message, and the test is green.

**Status:** fixed 2026-12-28. **Found:** 2026-12-28, while the release notes of v0.2.96 were written.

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

## Cause

`yo test` compiles a test body inside a synthesized `main`, so the body is a function body there and not a `test`
block. A condition that stayed unknown was accepted in every function body.

## Fix

`_run_undecided_condition` (`src/evaluator/builtins/comptime-assert.yo`): a condition that is still unknown and reads
a run-time value is an error that names the value and says to use `assert`. What reads one is decided by
`_run_time_part` (in the same file) from the condition as written: a binding that is not a compile-time
one, `runtime(..)`, or a call of a function that is no compile-time function. A condition that is unknown for another
reason is still accepted. Tests: `tests/comptime-overflow.test.yo`.
