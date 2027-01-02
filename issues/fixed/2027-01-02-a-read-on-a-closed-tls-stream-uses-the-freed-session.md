# A read on a closed `TlsStream` uses the freed session

**Severity:** S1: a use after free, and a crash, in a program without `unsafe`.

**Status: FIXED** in v0.2.100 (2027-01-02). Found 2027-01-02 in the audit of std's safe functions over `unsafe` bodies.

```yo ignore
s := io.await(TlsStream.connect("localhost", port, io)).unwrap();
io.await(s.close(io)).unwrap();
r := io.await(s.read(&mut buf.*, io));
```

```text
Invalid read of size 4
 Address 0x54a3850 is 0 bytes inside a block of size 5,568 free'd
Segmentation fault
```

(valgrind; the OpenSSL library itself is not built with AddressSanitizer.)

## Root cause

`close(self : &Self)` and `close_sync` freed the OpenSSL session, and the stream still held its address. The doc said that the stream must not be used afterwards, and nothing checked it. A read or a write that waits in another task, through an `Rc(TlsStream)`, has the same address; that case was read in the source and did not show an error in the one run.

## Fix

The session is freed by the stream's `Drop` and nowhere else: every future that uses it borrows the stream. `close` and `close_sync` close the socket and mark the stream, and `read`, `write` and `flush` on a closed stream are `.Err(.BadFileDescriptor)`. A read or a write that waited looks at the mark again when it goes on.

Test: `tests/crypto/tls.test.yo` (the live fetch, which needs the network).
