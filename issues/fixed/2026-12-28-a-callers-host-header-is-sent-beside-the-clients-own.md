# `fetch` with a `Host` header of the caller's sends two `Host` lines

**Severity:** S2 — a request with two `Host` headers must be answered 400 (RFC 9112 §3.2), and a proxy and its origin may each read a different one.

**Found:** 2026-12-28, while fixing `issues/fixed/http-client-omits-the-port-from-the-host-header.md`.

## Reproducer

```yo
{ fetch_with, FetchOptions } :: import("std/http/client");
main :: (fn(io : Io) -> unit)({
  opts := FetchOptions.new().with_header("Host", "example.test");
  _r := io.await(fetch_with("http://127.0.0.1:8000/", &opts, io));
});
export(main);
```

The listener received `Host: 127.0.0.1` and then `Host: example.test`.

## Root cause

`_prepare` (`std/http/client.yo`) set `Host` from the URL and then appended every header of
the options, `Host` included.

## Fixed, 2026-12-28

A caller's `Host` replaces the URL's (`set_host`). Test: `tests/http/http.test.yo`, "fetch
sends the URL's port in Host, and one Host".
