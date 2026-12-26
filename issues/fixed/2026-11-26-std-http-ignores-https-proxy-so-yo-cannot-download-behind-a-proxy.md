# `std/http` ignores `HTTPS_PROXY`, so `yo` cannot download anything behind a proxy

**Severity:** S2 — on a machine whose only way out is a proxy named by `HTTPS_PROXY` / `https_proxy`, every request the compiler makes itself fails: `yo upgrade`, `yo version check`, `yo version install`, the background update check and the download of a version that a `.yo-version` pins. `curl`, `git`, `scripts/install.sh` and dependency fetches go through the proxy and work.

**Status:** FIXED 2026-12-26 on `v0295/http-proxy`. Regression tests: `tests/http/proxy.test.yo`, `std/http/proxy.test.yo`, and the cli case `version-check-through-a-proxy`.

**Found:** 2026-11-26, by lane `dov-sd`, while exercising a download behind the Linux box's proxy; filed a second time on 2026-12-01 by lane `sd` (that report is merged here), and seen by the maintainer on 2026-12-26 as `yo upgrade` ending in `HTTP request timed out`.

## Reproducer

On a machine where `HTTPS_PROXY` names a working proxy and a direct connection to github.com never answers:

```text
$ yo upgrade
yo: error: HTTP request timed out
$ curl -s -o /dev/null -w "via proxy: %{http_code}\n" https://github.com/shd101wyy/Yo/releases/latest
via proxy: 302
$ curl --noproxy '*' -m 15 -s -o /dev/null -w "direct: %{http_code}\n" https://github.com/
direct: 000
```

Without a network, in a program run with `HTTP_PROXY` and `http_proxy` set to a local listener:

```yo
{ println } :: import("std/fmt");
{ fetch } :: import("std/http/client");
main :: (fn(io : Io) -> unit)({
  r := io.await(fetch("http://nonexistent.invalid/x", io));
  match(
    r,
    .Ok(resp) => println(`status ${resp.status}`),
    .Err(e) => println(`error ${e.*.to_string()}`)
  );
});
export(main);
```

The listener received no connection, and the program printed:

```text
error DNS lookup failed for nonexistent.invalid: name not found
```

## Root cause

`std/http/client.yo` always connected to the URL's host. It had no notion of a proxy, so it never sent the `CONNECT` an HTTPS proxy needs. The error named neither the host nor a proxy.

## Fix

- `std/http/proxy.yo`: `ProxyConfig` (`new`, `with_no_proxy`, `from_env`), the `no_proxy` matcher and the `CONNECT` tunnel. `FetchOptions.with_proxy` carries it. std reads no environment variable unless the program calls `ProxyConfig.from_env()`, so the program above still connects directly.
- An `https` request sends `CONNECT` and runs TLS in the tunnel (`TlsStream.connect_over`), with SNI and the certificate check for the target. Bytes that arrive behind the proxy's answer go to the handshake. An `http` request names the whole URL.
- The connection pool's key holds the proxy and its credentials. Redirects choose the proxy again.
- Every request in `src/` goes through `_fetch` in `src/version-cache.yo`, which fills the proxy from the environment and names the URL in an error.
- `HttpError.Timeout` names the host and the proxy; `HttpError.InvalidProxy` and `HttpError.ProxyRefused` are new. No message shows a proxy's password.
