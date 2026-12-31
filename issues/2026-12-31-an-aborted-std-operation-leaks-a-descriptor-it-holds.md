# An aborted std operation leaves open the descriptor it holds across its await

**Severity:** S3 (one descriptor for each aborted call that is pending at the abort; a long-lived server that races such calls runs out).

**Status:** OPEN. Found by reading `std` while fixing the buffers of the same shape; not reproduced.

## Where

A body that keeps a raw `i32` descriptor across an await closes it only on the paths that resume:

```yo ignore
fd := try(IoError.check(e.await(IO_file.openat(...))));
n := e.await(unsafe(IO_dir.getdents(fd, buf, size, e)));
e.await(IO_file.close(fd, e));
```

`read_dir` (`std/fs/dir.yo`), `TcpListener.bind` (`std/net/tcp.yo`), `UdpSocket.bind` (`std/net/udp.yo`), `UnixListener.bind`
(`std/net/unix.yo`) and the pipe ends of `Command.output` (`std/process/command.yo`).

## Fix

An owner whose `Drop` closes the descriptor, released from it when the operation hands the descriptor on.
