# A TLS read reports a TCP close without `close_notify` as a clean end of stream

**Severity:** S3 — a body read until the peer closes can be truncated by a dropped connection, and the reader cannot tell.

- Filed: 2026-12-04 by lane v84-e3d (ERRORS_AS_VALUES E-3d). Follow-up F-5 of the E-3d ruling; behaviour unchanged by E-3d; fix with F-1 (`issues/2026-12-04-a-tls-record-failure-read-through-reader-has-no-detail.md`).

## What happens

`_tls_read` (`std/crypto/tls.yo`) answers `.Ok(0)` in two cases:

- OpenSSL reports `SSL_ERROR_ZERO_RETURN`: the peer sent `close_notify`, a
  clean end of the session;
- `_feed_rbio` reads 0 bytes from the socket while OpenSSL wants more
  (`SSL_ERROR_WANT_READ`): the TCP stream ended with no `close_notify`.

The second is a truncation: an attacker or a broken middlebox that drops the
connection ends the plaintext stream early, and `read` reports it as the end.
rustls reports it as `UnexpectedEof`; OpenSSL 3 does too unless
`SSL_OP_IGNORE_UNEXPECTED_EOF` is set. A read-until-close consumer (an
HTTP/1.0 body without `Content-Length`, `Reader.read_to_end`) accepts the
truncated body.

Since 2026-12-28 the HTTP client finds the cut by itself in a body with a `Content-Length`
(`HttpError.IncompleteBody`) and in a chunked one. What is left is a body that ends with the connection.

## Reproducer

Code reading: the `WANT_READ` branch of `_tls_read` sets `out = 0;
settled = true` when `_feed_rbio` returns 0. A program sees it with a peer
that closes its TCP socket mid-response without `SSL_shutdown`.

## Fix (planned)

The `WANT_READ`-then-EOF case becomes `_TlsIoError.Closed` (the trait's
`.Err(IoError.UnexpectedEof)`); only `SSL_ERROR_ZERO_RETURN` is `.Ok(0)`.
Its test closes the server's socket without `close_notify` and expects
`UnexpectedEof` through `Reader.read_to_end`.
