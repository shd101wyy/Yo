# An aborted open loses the descriptor the kernel delivers

**Severity:** S3 (one descriptor for each task aborted while an `openat` is pending; a server that races opens against a timeout runs out).

**Status:** OPEN. Seen under io_uring with v0.2.97's runtime. `accept` and `socket` read the same way in the runtime; they were not run.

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

The result of an aborted operation is never read. Where the operation opens a descriptor and the cancellation comes too late, the
descriptor in the completion belongs to nobody.

## Fix

The runtime closes the descriptor of a successful completion of an opening operation whose future was aborted.
