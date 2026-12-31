# An aborted std operation leaks the C buffer it holds across its await

**Severity:** S3 (one allocation for each aborted call; a datagram send or connect is rarely pending).

**Status:** fixed (v0.2.99). Every buffer that `std/net`, `std/fs` and `std/process` hold across an await is owned: the socket addresses
of `UdpSocket`'s `bind`, `connect` and `send_to` and of `TcpListener.bind` and `UnixListener.bind`; the `statx` buffers of `exists`,
`try_exists`, `is_file`, `is_dir`, `canonicalize`, `metadata`, `symlink_metadata` and `file_type`; `read_dir`'s entry buffer; the argument
and environment arrays and the pipe buffers of `Command`. A buffer only leaks where the operation is still pending at the abort, which
depends on the I/O backend. Test: `tests/async/aborted-std-buffers.test.yo`.

## Where

`std/net/udp.yo` (`bind`, `connect`, `send_to`) and `std/net/tcp.yo` (`TcpListener.bind`) take `make_sockaddr(addr)`, await the operation
and free the buffer after it:

```yo ignore
saddr := make_sockaddr(addr);
r := e.await(unsafe(IO_tcp.connect(fd, saddr.buf, saddr.len, e)));
unsafe(IO_tcp.free_sockaddr(saddr));
```

A task aborted at the await never reaches the free.

## Fix

`TcpStream.connect` already holds the buffer in `_OwnedSockAddr`, whose `Drop` frees it; these sites need the same owner.
