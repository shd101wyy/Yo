# `std/http` ignores `HTTPS_PROXY`, so `yo` cannot download anything behind a proxy

**Severity:** S3 — on a machine whose only way out is a proxy named by `HTTPS_PROXY` / `HTTP_PROXY`, every download the compiler makes itself fails at the transport; `curl`, `git`, `scripts/install.sh` and dependency fetches go through the proxy and work.

**Status:** OPEN, seen on develop 7c281c71f9.

**Found:** 2026-11-26, by lane `dov-sd`, while exercising a download behind the Linux box's proxy.

## Reproducer

```yo
{ println } :: import("std/fmt");
{ fetch } :: import("std/http/client");
main :: (fn(io : Io) -> unit)({
  r := io.await(fetch("http://nonexistent.invalid/x", io));
  match(
    r,
    .Ok(resp) => println(`status ${resp.status}`),
    .Err(e) => println(`error ${e.to_string()}`)
  );
});
export(main);
```

Run it with `HTTP_PROXY` and `http_proxy` set to a local listener, `http://127.0.0.1:<port>`. The listener receives no connection, and the program prints:

```text
error DNS lookup failed for nonexistent.invalid: name not found
```

The command that downloads in the compiler today is `yo version` (`src/version-cache.yo` calls `fetch_with`).

## Root cause

`std/http/client.yo`'s `fetch_with` opens a direct TCP connection to the URL's host. It reads no proxy variable, so it never sends the `CONNECT` an HTTPS proxy needs.

## Fix direction

Honour `HTTPS_PROXY` / `https_proxy` for `https://` URLs and `HTTP_PROXY` / `http_proxy` for `http://` ones, minus `NO_PROXY` / `no_proxy` hosts: connect to the proxy, send `CONNECT host:443`, then run the TLS handshake on that stream. Whether `std/http` reads the environment itself or `FetchOptions` takes a proxy that the CLI fills from the environment is a design choice (the explicit option is the house style).
