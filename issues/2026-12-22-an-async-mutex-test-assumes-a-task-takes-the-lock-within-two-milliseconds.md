# An async-mutex test assumes a spawned task takes the lock within two milliseconds

**Severity:** S3 — a flaky test: `tests/async-mutex.test.yo`, "a contended lock suspends the waiter, and the loop stays live", failed one develop battery and passed the next with the same code.

- Filed: 2026-12-22, by the v0.2.91 coordinator while cutting the release.
- Status: open.

## What happened

Develop run 50896491935 at `9b0d753442`, job 157155827279 (`test-wasm32_emscripten shard 0/2`):

```text
  ✗ a contended lock suspends the waiter, and the loop stays live
    Test failed with exit code 256
    the holder is inside its section (at tests/async-mutex.test.yo:81:3)
    Aborted()
```

The same shard passed at `b7038e8747` (run 50921864880), whose only changes are docs, issues and the memory-ratchet baseline.

## Cause (read in the test, not reproduced)

The test spawns a holder that locks the mutex and then sleeps 10 ms inside its section. The main task sleeps 2 ms and asserts that the mutex is locked. Both are timers, so nothing orders the holder's `lock` before the assertion. On a loaded runner the main task can resume first, or after the holder has already finished.

## Fix

Order the two tasks by an event instead of a sleep: the holder signals (a `Waker`, a one-shot channel or a second mutex) once it is inside its section, and it leaves the section only after the waiter has been spawned. Then look for the same `sleep` then `assert` shape in the other async tests.

## Test

The test itself, with no `sleep` that an assertion depends on.
