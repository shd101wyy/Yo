# `yo test` spends six seconds on removing a binary that a failed compile never wrote

**Severity:** S3 — a wrong warning and a delay after every test file that does not compile

**Status:** open. Found 2026-12-30 while writing tests for the proof kernel.

When the batch does not type-check, there is no binary and no C file. `_remove_batch_artifact` (`src/cli.yo`) tries eight
times to remove each, with pauses that add up to about 3 s, and then blames a lock:

```
  warning: could not remove batch artifact tests/internal/.yo_selftest_batch_1181225_1_0.bin (still locked?) — leaving it behind
  warning: could not remove batch artifact tests/internal/.yo_selftest_batch_1181225_1_0.bin.c (still locked?) — leaving it behind
```

The files are not there afterwards, and never were.

## Reproduce

```yo ignore
test("t", {
  never := usize(1);
});
```

`yo test tmp/t.test.yo` prints E0407, waits, and prints the two warnings.

## Root cause

`_try_remove_once` reports a failure without its reason, so "no such file" looks like "in use". A path that does not exist
needs no removal: check for it first, or take `NotFound` as removed.
