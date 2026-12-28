# On Windows, a task in a socket or pipe operation when `main` returns is not released

**Severity:** S3 — a leak at the end of the program: the task, what it captured and what its body holds. Drops that should run there do not run. A thread that the program spawns is not affected: it runs its event loop until its operations are done before it ends.

**Status:** fixed (v0.2.96).

## Reproducer

`tests/async/task-release-at-exit.test.yo`, "a task that reads from a silent peer": a spawned task awaits `TcpStream.read`, and the peer sends nothing. On `windows-latest` the native run 52233575064 of develop ended it with:

```
a task pending at the end of the body was not released (at tests/async/task-release-at-exit.test.yo:42:79)
```

The other systems release the task.

## Cause

`__yo_io_cleanup` (`src/codegen/async/runtime-io-windows.yo`) aborted the tasks that wait for a timer, a blocking accept or a parked pipe read. Then it dropped the list of pending socket operations and closed the completion port. IOCP cannot take an operation back: the kernel owns its buffer, which is in the task, until its packet is dequeued. Nobody dequeued the packets, so nothing woke these tasks and nothing could release them. That holds for every operation whose completion is a packet:

| Operation | Released when `main` returned, before | Now |
| --- | --- | --- |
| socket read, write | no | yes |
| accept on a TCP listener (`AcceptEx`) | no, and the socket made for the connection leaked | yes |
| connect (`ConnectEx`) | no | yes |
| a `timeout` over one of these, or a task aborted in one just before the end | no | yes |
| pipe write (a pool worker is inside `WriteFile`) | no | yes |
| file read, write (when it does not complete at once) | no | yes, by the same code; no test reaches it |
| directory watch | its operation record leaked | the record is recycled |
| accept on a Unix listener, pipe read, sleep | yes | yes |

## Fix

The cleanup calls `__yo_win_finish_pending_ops` while the port is still open. It cancels the operations and dequeues packets until none is pending. Each packet completes its future as in the running loop, which queues the task, and the drain of the thread's exit releases it.

- A socket operation is cancelled with `CancelIoEx`.
- A pipe write that blocks on a full pipe is cancelled with `CancelSynchronousIo`, aimed at the worker's thread. The worker records its thread id only while it is inside `WriteFile`, under a lock, so the request cannot reach another job of the pool. A request that comes before the worker has entered `WriteFile` is lost, so it is repeated every millisecond.
- A pipe write that waits behind another one never started; it fails with `ECANCELED`.
- A file operation is only waited for.

An operation that does not end is given up after a second in which no packet arrives: its task stays allocated, because its buffer is still in use. No test reaches this.

## Tests

`tests/async/task-release-at-exit.test.yo` has five new tests: a write to a peer that never reads, the two accepts, a connect (Windows only), a pipe read with two pipe writes, and a `timeout` over a silent read together with an aborted read. On Windows, x64 and arm64, these five and the silent read fail with the old runtime, each with the message above.
