# An aborted `UdpSocket` send or connect leaks its socket address

**Severity:** S3 (one allocation for each aborted call; a datagram send or connect is rarely pending).

**Status:** OPEN. Found by reading `std/net` while fixing the pending accept; not reproduced.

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
