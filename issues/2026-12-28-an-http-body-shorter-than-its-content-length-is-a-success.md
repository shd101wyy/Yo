# An HTTP body shorter than its `Content-Length` is a success

**Severity:** S2 — a download that breaks off is handed to the caller as a whole one, with status 200.

**Status:** open. **Found:** 2026-12-28 by a download of the bundled toolchain through a proxy that closed the connection
after 10 of 32 MB. `yo toolchain install` refused the file, by its SHA-256, and not because the client had said anything.

## Reproducer

```yo
{ println } :: import("std/fmt");
{ fetch } :: import("std/http/client");
main :: (fn(io : Io) -> unit)({
  match(
    io.await(fetch("http://127.0.0.1:18473/", io)),
    .Ok(resp) => println(`status ${resp.status}, body of ${resp.body.len()} bytes, Content-Length ${resp.get_header("Content-Length").unwrap_or(`none`)}`),
    .Err(e) => println(`error: ${e}`)
  );
});
export(main);
```

With a server that answers `HTTP/1.1 200 OK`, `Content-Length: 100`, ten bytes, and closes:

```text
status 200, body of 10 bytes, Content-Length 100
```

RFC 9112 §8: such a message is incomplete, and a client must not take it for the whole. curl fails with code 18, and Rust's
hyper with `IncompleteMessage`.

## Cause

`message_framer` (`std/http/wire.yo`), in the loop that reads a body of a known length: "Closed before the body was all
here: what arrived is handed on". It returns `.Ok` there. The chunked branch below it already fails, with
`MalformedChunkedBody("connection closed before the terminating zero chunk")`. `read_http_message` serves the server too, so
a request cut short reaches a handler in the same way.

`2026-12-04-a-tls-read-reports-a-tcp-close-without-close-notify-as-a-clean-end-of-stream.md` is the layer below. Its fix
would find the cut under TLS alone, and this reproducer has none.

## Fix direction

Return an `HttpError` that gives the number of bytes that came and the number announced, in both cases of the loop. The
callers in `src/` (`version-cache.yo`, `fetch.yo`) then say that the download broke off instead of showing two hashes.
