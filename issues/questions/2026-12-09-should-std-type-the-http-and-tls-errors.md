# Should std's HTTP, TLS and `fs/file` functions return typed errors instead of `AnyError`?

**Kind:** design question: an open decision, not a defect. Filed 2026-12-09 by lane `v87-fx` from [VERDICTS-103](../../plans/verdicts/VERDICTS-103.md) §3 item 3, so the count below has a date.

## The question

E-3 ([`ERRORS_AS_VALUES`](../../plans/reference/ERRORS_AS_VALUES.md), amendment 5) wants "typed errors at E-3 where one existing error enum covers a function". On develop `13eb199ee` std has **27** signatures that return `Result(_, AnyError)`, in 5 files: `http/client.yo` 12, `http/server.yo` 6, `crypto/tls.yo` 5, `fs/file.yo` 2, `http/wire.yo` 2 (VERDICTS-103 `census.py`, measured). Read body by body:

| Class | Count | What typing it needs |
| --- | --- | --- |
| Only one typed enum reaches the body | 13 (ten use `IoError` or `UrlError` throughout; three also pass an `AnyError` on) | Nothing new for the ten: the signature names the enum. The three follow their callee |
| The body `try`s two or more typed enums | 2: `_connect` (`http/client.yo`) and `TlsStream.connect` (`crypto/tls.yo`), both `NetError` and `IoError` | A composite enum and one `From` statement (FX1's form) |
| The body crosses a second enum by boxing its own error by hand (`dyn(Box.new(HttpError.…))`) | 4: `_prepare`, `_fetch_once`, `_fetch_follow`, `_fetch_deadline` | A composite enum over `UrlError`, `NetError`, `IoError`, `TlsError` and `HttpError`'s own variants |
| Pass an `AnyError` on, or only build one | 8 | Follows the rest |

Typing the whole HTTP and TLS stack takes two composite enums (TLS over `NetError` and `IoError`; the client over `UrlError`, `NetError`, `IoError` and `TlsError`), about six wrapper `From` lines and their `Display` impls (estimated). `TimeoutError` to `HttpError.Timeout` is not a wrapper and stays written. std's public error enums carry `String` messages (`HttpError.ConnectionFailed(msg)`, `TlsError.Io(detail)`), so typing also decides whether those become wrapper variants.

## Options

| | Option | Cost |
| --- | --- | --- |
| A | **Type the ten single-enum signatures now**; leave the cross-enum functions on `AnyError` | Signature edits and their callers; no new enum |
| B | A, and **type the stack**: the two composite enums, the wrapper variants in place of the `String`-message variants where they hide a typed error | M: a public API change across `std/http` and `std/crypto/tls`, docs in both languages |
| C | **Keep `AnyError`** for the HTTP and TLS layer as an application-facing boundary | None now; the exhaustive `match` stays unavailable to callers |

## Recommendation

A in the P-2 lane's next std pass, B decided there with its own API review. A costs no design and gives the ten functions the typed result amendment 5 asks for. B is an API choice about `HttpError`'s variants that FX1 does not answer and should not ship as a side effect of a diagnostics change.
