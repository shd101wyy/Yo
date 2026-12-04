# A TLS record failure read through `Reader` has no detail

**Severity:** S3 — a failed `https` body read says `stream contained malformed data` and loses OpenSSL's reason.

- Filed: 2026-12-04 by lane v84-e3d (ERRORS_AS_VALUES E-3d). Follow-up F-1 of the E-3d ruling (`io` traits fail with `IoError`); target v0.2.85.

## What happens

`Reader` and `Writer` fail with `IoError`, a `Copy` classification enum with
no payload. `TlsStream`'s trait impls (`std/crypto/tls.yo`) classify a
record-layer failure (`_TlsIoError`) with `_classify`:

| What happened | Trait result |
| --- | --- |
| the socket failed | that `IoError` |
| OpenSSL rejected a record | `.Err(IoError.InvalidData)` |
| the transport ended while the session needed bytes | `.Err(IoError.UnexpectedEof)` |

The OpenSSL text (`_ssl_err_string()`, carried by
`_TlsIoError.Protocol(detail)`) is dropped at that point. Every reader that
goes through the trait sees only `InvalidData`: `BufReader(TlsStream)`,
`std/http/client`'s `_Transport` and so `fetch` over `https`, whose error
used to read `tls i/o failed: <OpenSSL reason>`.

The inherent conveniences (`write_str`, `write_string`, `close`, `connect`)
still box `TlsError.Io(detail)` and keep the text.

## Reproducer

Code reading: `_classify` in `std/crypto/tls.yo` maps
`.Protocol(detail : _)` to `IoError.InvalidData`. A program sees it with any
TLS peer that sends a corrupt record after the handshake.

## Fix (planned)

`TlsStream.take_error : (fn(self : &Self) -> Option(TlsError))`, after
Rust's `TcpStream::take_error`: the stream keeps its last protocol failure,
the trait result stays `IoError`, and `http/client`'s transport reads it so
`fetch` reports the OpenSSL text again. Its test drives a bad record through
`BufReader(TlsStream)` and reads the detail back.
