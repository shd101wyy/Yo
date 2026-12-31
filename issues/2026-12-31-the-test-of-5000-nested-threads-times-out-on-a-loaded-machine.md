# The test of 5000 nested threads times out on a loaded machine

**Severity:** S3 (a red test of a right program)

`tests/thread.test.yo`, "Test a spawned thread joins a thread of its own, 5000 times", makes 10,000 threads one after the
other. On the 32-thread Linux box at a load of 53 to 59 it takes 28 to 35 s (12 runs of 12 finished), and a file that runs
beside other tests goes over the limit of 60 s:

```text
Test timed out after 60 s: "Test a spawned thread joins a thread of its own, 5000 times" in ./tests/thread.test.yo was still running.
```

Three runs of the file failed so on 2026-12-31, inside the language suite. It is no regression: the program that v0.2.96 makes
takes the same time.

## Reproducer

`yo test ./tests/thread.test.yo --parallel 1` while the machine has a load of about twice its cores.

## Fix

The count is there for emscripten, where each thread that was never reclaimed kept its memory until the heap ran out. Find
the smallest count that still fails without that repair, and use it, or count fewer rounds on the native targets.
