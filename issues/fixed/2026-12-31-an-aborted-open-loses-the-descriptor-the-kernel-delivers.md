# An aborted open loses the descriptor the kernel delivers

**Severity:** S3 (one descriptor for each task aborted while an `openat` is pending; a server that races opens against a timeout runs out).

**Status:** fixed 2027-01-01 (v0.2.99) on Linux and macOS. Seen under io_uring with v0.2.97's runtime, and once in 200
runs of `tests/async/aborted-std-descriptors.test.yo` on a Linux arm64 runner (the `openat` of `read_dir`).


## Reproducer

Count the lowest free descriptor before and after aborting a `read_dir` whose `openat` is still pending:

```yo ignore
_w := io.await(read_dir(&here, io)); // the loop opens its own descriptors first
before := next_fd();
h := io.spawn(read_dir(&here, io));
h.abort(); // at once: the open has not completed
_r := h.await();
// next_fd() == before + 1
```

## Root cause

The result of an aborted operation is never read. Where the operation opens a descriptor, the descriptor in the result
belongs to nobody. It happens at two moments: the open has not completed at the abort, or it has completed and the task
that awaits it has not run again.

## Fix

`__yo_async_io_cancel`, which the abort of the awaiting task calls, marks the operation abandoned. The release of an
operation that is abandoned, succeeded and opened a descriptor (`openat`, `accept`, `socket`) closes it
(`__yo_io_op_slot_free`, `src/codegen/async/runtime-core.yo`).

Not reached: Windows, where the descriptor kinds differ and the two tests are skipped; wasm.

## Test

`tests/async/aborted-std-descriptors.test.yo`, one test for each of the two moments.
