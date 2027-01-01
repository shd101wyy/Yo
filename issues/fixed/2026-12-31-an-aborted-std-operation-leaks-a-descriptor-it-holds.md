# An aborted std operation leaves open the descriptor it holds across its await

**Severity:** S3 (one descriptor for each aborted call that is pending at the abort; a long-lived server that races such calls runs out).

**Status:** fixed (v0.2.99). Reproduced by `tests/async/aborted-std-descriptors.test.yo`: three aborted `Command.output` calls left 8
descriptors open.

## Fix

`std/sys/file` has an owner, `OwnedFd`, whose `Drop` closes the descriptor; `take` hands it on. `read_dir`, `TcpListener.bind`,
`UdpSocket.bind`, `UnixListener.bind`, `Command.output` and `Command.spawn` hold their descriptors in it, and the drain of a pipe owns
the end it reads. A descriptor that an operation is still opening when its task is aborted is not reached by this:
`issues/fixed/2026-12-31-an-aborted-open-loses-the-descriptor-the-kernel-delivers.md`.

## Where

A body that keeps a raw `i32` descriptor across an await closes it only on the paths that resume:

```yo ignore
fd := try(IoError.check(e.await(IO_file.openat(...))));
n := e.await(unsafe(IO_dir.getdents(fd, buf, size, e)));
e.await(IO_file.close(fd, e));
```

`read_dir` (`std/fs/dir.yo`), `TcpListener.bind` (`std/net/tcp.yo`), `UdpSocket.bind` (`std/net/udp.yo`), `UnixListener.bind`
(`std/net/unix.yo`) and the pipe ends of `Command.output` (`std/process/command.yo`).
