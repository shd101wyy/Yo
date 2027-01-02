# An aborted open or accept loses the handle on Windows

**Severity:** S3 (one handle for each task that is aborted at one of two moments; a server that races accepts against a timeout runs out).

**Status:** open. Found 2027-01-01 by reading the code; not seen in a run.

The Windows half of `issues/fixed/2026-12-31-an-aborted-open-loses-the-descriptor-the-kernel-delivers.md`.

## Where

`src/codegen/async/runtime-io-windows.yo`:

- `__yo_async_accept_op`: an `AcceptEx` that connects before the `CancelIoEx` of the abort takes effect delivers a socket
  to an aborted task, and so does a finished accept whose awaiter has not run again. A blocking accept that is still
  pending already closes what it accepts later.
- `__yo_async_openat_op` and `__yo_async_socket_op` complete at their start: the result is lost only when the awaiter
  yields before it reads it and is aborted in that turn.

## Root cause

The release of an operation that is abandoned calls its `discard_result` (`src/codegen/async/runtime-core.yo`). The Linux
and macOS runtimes set it in these three operations to close the descriptor, and the Windows runtime sets it nowhere.

## Fix direction

Set `discard_result` in the three operations, with a function that forgets the append mark of the descriptor and closes
it. The branch `v0299/abort-late-handles-windows` has this change; it was never run on Windows.

## Test

None on Windows: `tests/async/aborted-std-descriptors.test.yo` skips it, because handles are not numbered like
descriptors. A test there can count the handles of the process (`GetProcessHandleCount`) around many aborted accepts.
