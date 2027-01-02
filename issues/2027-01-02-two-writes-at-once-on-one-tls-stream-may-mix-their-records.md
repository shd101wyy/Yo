# Two writes at once on one `TlsStream` may mix their records

**Severity:** S2: a broken connection when two tasks write to one stream. Found by reading, not run.

**Status: OPEN.** Found 2027-01-02 in the audit of std.

`Rc(TlsStream)` lets two tasks of one thread write. `_flush_wbio` (`std/crypto/tls.yo`) takes a chunk of ciphertext from the session's outgoing buffer and sends it with `stream_write`, which waits when the socket is full. A second task then writes, takes the next chunk, and sends it while the first chunk is half sent. The peer sees a record that is cut by another one and ends the session.

A read has the same path: it flushes before it waits for input.

`BufWriter` had the like (`issues/fixed/2026-12-20-bufwriter-flush-clears-bytes-written-during-its-suspension.md`) and serves one flush at a time since. The same repair fits: a mark in the stream's state, and waiters.
