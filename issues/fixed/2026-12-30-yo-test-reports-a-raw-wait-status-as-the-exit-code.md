# `yo test` reports a raw wait status as the exit code

**Severity:** S3: the test fails as it should, and the number in the message is wrong.

**Status:** fixed (v0.2.99). Test: `tests/cli-cases/test-failure-names-exit-code-or-signal`.

## Reproducer

A test that AddressSanitizer stops (it ends with `exit(1)`):

```yo
{ malloc, free } :: import("std/libc/stdlib");
{ assert } :: import("std/assert");

read_at :: (fn(p : *i32) -> i32)(unsafe(p.*));

test("a read of a freed block", {
  block := unsafe(malloc(usize(16))).unwrap();
  p := (*i32)(block);
  unsafe({
    p.* = i32(7);
  });
  unsafe(free(.Some(block)));
  k := unsafe(read_at(p));
  assert((k == i32(7)) || (k != i32(7)), "any value");
});
```

```text
$ yo test freed.test.yo --cc clang -v
  ✗ a read of a freed block
    Test failed with exit code 256
```

Seen with both backends. The process exited with 1; 256 is the wait status.

## Cause

`src/cli.yo` takes `run.out.status.raw` into `t_status` and prints it in `Test failed with exit code ${t_status.to_string()}`. A test that `abort()` ends reads "exit code 6", which is the signal's number and no exit code either.

## Fix

The runner prints `Test failed: exit code 1` for a process that exited and
`Test failed: killed by signal SIGABRT (6)` for one that a signal ended
(`_process_end_text`, `src/cli.yo`). The line for a forked worker that ended
without a verdict says the same.
