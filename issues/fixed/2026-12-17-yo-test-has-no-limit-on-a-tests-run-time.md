# `yo test` has no limit on a test's run time; `--compile-timeout-ms` covers the compile only

**Severity:** S3 — a test that never returns hangs the whole run with no verdict, so the caller (a CI job, an agent's loop) waits for its own outer timeout and learns neither which test hung nor the result of the tests after it.

**Status:** FIXED in v0.2.93 (SK10). Found 2026-12-17 (`plans/backlog/SILK_ADOPTION_CANDIDATES.md` §8, F2 and SK10, probe `p7`). Silk's test runner stops a test "that never finishes after 60 seconds, and the rest still run"; Yo's runner had no such bound.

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

## Fix

`yo test --timeout <seconds>` (default 60, `0` = none). Each test already ran in
its own process (the batch binary with `YO_TEST_INDEX`, or `wasmtime`/`node`
running it), and files run one after another or one per forked worker
(`YO_TEST_FORK`), so the clock is on that process: `_run_test_binary` in
`src/cli.yo`. On Linux and macOS the test is spawned into a new process group,
its two pipes are read under `poll` with a deadline, and at the limit the group
gets SIGTERM and then SIGKILL; the runner forwards SIGINT, SIGTERM, SIGHUP and
SIGQUIT to that group, which is not the terminal's foreground group. On Windows
the test is put in a job object, which is terminated at the limit. The compile
keeps its own bound, `--compile-timeout-ms`.

A second shape the same wait hid: a test that returned while a process it had
started still held its output open also hung the run. It is over the limit too.

## Test

`tests/cli-cases/test-timeout` (a hang cannot be a suite test): with
`--timeout 5`, a test that never returns, one that never returns with a child
process, and one that leaves a child holding its output are each reported as
failed, the two passing tests pass, the run exits 1, and no child process is
left.
