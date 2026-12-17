# `yo test` has no limit on a test's run time; `--compile-timeout-ms` covers the compile only

**Severity:** S3 — a test that never returns hangs the whole run with no verdict, so the caller (a CI job, an agent's loop) waits for its own outer timeout and learns neither which test hung nor the result of the tests after it.

**Status:** OPEN. Found 2026-12-17 (`plans/backlog/SILK_ADOPTION_CANDIDATES.md` §8, F2 and SK10, probe `p7`). Silk's test runner stops a test "that never finishes after 60 seconds, and the rest still run"; Yo's runner has no such bound.

## Reproducer

`issues/repros/2026-12-17-yo-test-has-no-limit-on-a-tests-run-time.yo` (copy it to `tmp/hang.test.yo`):

```yo
{ assert } :: import("std/assert");

spin :: (fn(n : i32) -> i32)({
  mut(i) := n;
  while(i != i32(-1), {
    i = cond((i > i32(1000)) => i32(0), true => (i + i32(1)));
  });
  i
});

test("a hangs", {
  assert(spin(i32(0)) == i32(-1), "never returns");
});

test("b passes", {
  assert(i32(1) == i32(1), "one");
});
```

```
$ timeout 100 yo test tmp/hang.test.yo
...                      # the compile's C warnings, then nothing: still running when killed
$ echo $?
124
```

Measured with the v0.2.89 seed (100 s) and again with the v0.2.91 chain's stage 1 (a 40 s `timeout`, the runner at 33 % CPU: no verdict). A test that traps instead of looping is handled (probe `p6`: the trapping test fails, the next one runs, `2 passed, 1 failed`), so the isolation exists; only the clock is missing.

## Root cause

The runner bounds the compile and nothing after it. `--compile-timeout-ms` (`src/cli.yo:7443`) is forwarded to the compile child as `--compile-timeout-ms` (`src/cli.yo:8211`, default 600000); the run side waits with `waitpid(-1, ..., 0)` in `_test_fork_wait_any_posix` (`src/cli.yo:7247`), a blocking wait with no deadline, and `_test_fork_settle` loops on it until the pool drains.

## Fix direction

`yo test --timeout <seconds>` (default 60, `0` = none): a worker that outlives it is killed, its file is reported as failed with the name of the test that was running, and the other files and tests still run. The wait needs a deadline (`waitpid` with `WNOHANG` plus a sleep, or an alarm), and the per-test case needs the same bound inside a file so the tests after the hung one run. The 60 s default is Silk's; Yo's heaviest single tests need measuring before it is fixed, and the bound applies to the run, not the compile. Slot: v0.2.93 (SK10).

## Test

Lands with the fix, as a CLI case (a repro that hangs cannot be a suite test): the file above with `--timeout 5` must end in a few seconds with `a hangs` failed, `b passes` passed, and a nonzero rc. The repro under `issues/repros/` is the failing case until then.
