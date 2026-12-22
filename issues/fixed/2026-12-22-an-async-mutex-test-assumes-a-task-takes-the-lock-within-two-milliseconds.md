# An async-mutex test assumes a spawned task takes the lock within two milliseconds

**Severity:** S3 — a flaky test: `tests/async-mutex.test.yo`, "a contended lock suspends the waiter, and the loop stays live", failed one develop battery and passed the next with the same code.

- Filed: 2026-12-22, by the v0.2.91 coordinator while cutting the release.
- Status: fixed 2026-12-22. It failed again in develop run 50979545609 at `81da331396` (the same shard and assertion).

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

Two more mutexes order the tasks. The main task yields until the holder has the lock, spawns the waiter, yields until the waiter has started, and only then opens the gate that lets the holder leave its section. The holder's 10 ms timer still runs with the waiter parked, which is what the test is about. No assertion depends on a sleep.

## Test

The test itself, with no `sleep` that an assertion depends on.
