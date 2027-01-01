# An aborted open or accept loses the handle on Windows

**Severity:** S3 (one handle for each task aborted at one of two moments; a server that races accepts against a timeout runs out).

**Status:** fixed 2027-01-01 (v0.2.99), found and repaired by reading: never run on Windows.

The Windows half of `issues/fixed/2026-12-31-an-aborted-open-loses-the-descriptor-the-kernel-delivers.md`.

## Where

`src/codegen/async/runtime-io-windows.yo`:

- `__yo_async_accept_op`: an `AcceptEx` that connects before the `CancelIoEx` of the abort is honoured delivers a socket to
  an aborted task, and so does a finished accept whose awaiter has not run again. (A blocking accept that is still pending
  already closes what it accepts later.)
- `__yo_async_openat_op` and `__yo_async_socket_op` complete at their start: the result is lost only when the awaiter
  yields before it reads it and is aborted in that turn.

## Fix

The three operations set `discard_result`, as on Linux and macOS.

## Test

None on Windows: `tests/async/aborted-std-descriptors.test.yo` skips it, where handles are not numbered like descriptors.
