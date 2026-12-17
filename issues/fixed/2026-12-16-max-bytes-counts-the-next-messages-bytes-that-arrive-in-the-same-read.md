# `max_bytes` counts the next message's bytes that arrive in the same read

**Severity:** S2 — a std API returned a wrong value: `read_http_message_buffered` (and `read_http_message`, which `HttpServer.serve` reads requests with) answered `HttpError.ResponseTooLarge` for a message that fits `max_bytes` whenever the read that completed it also delivered bytes of the next, pipelined message.

**Status:** fixed on `v0290/wire` (COROUTINES C-4) by the conversion of the read loop to `message_framer`; the regression test is in `tests/http/wire.test.yo`.

Found 2026-12-16 by the v0.2.90 `wire` lane while converting `std/http/wire.yo`'s read loop to a `coro`.

## Reproducer

Two responses that arrive in one read, read with a ceiling of exactly the first one's length (`tests/http/wire.test.yo`, "max_bytes does not count the next message's bytes that arrive in the same read"):

```yo ignore
r := _scripted(`${_R1}${_R2}`, usize(4096));
carry := Rc.new(RefCell(ArrayList(u8)).new(ArrayList(u8).new()));
first := io.await(wire.read_http_message_buffered(&r, String.from(_R1).len(), wire.MessageKind.Response, &carry, io)).expect("unexpected error");
```

On develop `828cc2c7d`:

```text
✗ max_bytes does not count the next message's bytes that arrive in the same read
  a message of exactly max_bytes is framed, got Response too large (at tests/http/wire.test.yo:287:7)
```

## Root cause

The read loop checked the ceiling per read, before buffering it: `(result.len() + n) > max_bytes`. The `n` bytes of a read are not all this message's: the framing decision that follows can end the message inside them and carry the rest. So a peer that pipelines (a client sending its next request behind the first, a server writing two responses at once) made a fitting message too large, and the failure depended on how the peer's writes coalesced.

## Fix

`message_framer` checks the ceiling on the message's own bytes: when it asks for more (every byte in hand is the message's then), and when it ends the message, after cutting it at its boundary. The bound on what a hostile peer can make it hold is unchanged: `max_bytes` plus one read. The bytes carried over from the previous message are counted as this message's, which they are; the old loop did not count them.
