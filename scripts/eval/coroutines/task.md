# Task

Write three push-driven programs in Yo. Each has a PRODUCER, a value the caller drives one step at a
time by calling `c.resume(arg)` (the page above shows how to make one), and a CONSUMER function that
drives it. Every `resume` returns `.Yielded(value)` or `.Complete(result)`.

1. A framed decoder. `decoder()` takes one byte (`u8`) per resume. A frame is a length byte `n`
   (1 to 255) followed by `n` payload bytes. Each resume yields `.Some(payload)` (an `ArrayList(u8)`)
   when that byte completes a frame, otherwise `.None`. A length byte of `0` completes the decoder
   with the number of frames decoded (`i32`). Yield type `Option(ArrayList(u8))`, return type `i32`.

   `decode_all(bytes : &ArrayList(u8)) -> i32` feeds the bytes in order. For each frame it prints
   `frame <length> <sum of its bytes>`. It returns the decoder's result, or `-1` if the bytes run out
   first.
2. A client handshake. `handshake(user : String)` takes the server's line (`String`) per resume. The
   first resume takes the greeting. If it starts with `220`, it yields `HELO <user>`; otherwise it
   completes with `.Err(.BadGreeting)`. The next line must start with `250`; then it yields
   `AUTH <user>`, otherwise it completes with `.Err(.Refused)`. The line after that must start with
   `235`; then it completes with `.Ok(Session(user : user))`, otherwise with `.Err(.Denied)`. Yield
   type `String`, return type `Result(Session, HandshakeError)`.

   `run_handshake(user : String, replies : &ArrayList(String)) -> Result(Session, HandshakeError)`
   feeds the replies in order. For each yielded line it prints `send: <line>`. It returns the result,
   or `.Err(.Refused)` if the replies run out first.
3. A thermostat controller. `controller()` takes a `&World` per resume (read it; do not keep it). It
   starts in mode `Idle`, and at each resume first updates the mode:
   - from `Idle`: `Heat` if `temp < target - 2`, `Cool` if `temp > target + 2`, else `Idle`;
   - from `Heat`: `Idle` once `temp >= target`;
   - from `Cool`: `Idle` once `temp <= target`.

   It then yields the new mode (a `Command`). When `stop` is true, it completes instead with how
   many times the mode changed (`i32`). Yield type `Command`, return type `i32`.

   `simulate(start : i32, target : i32, ticks : i32) -> i32` owns a `World` (`temp` = `start`,
   `stop` = false). For each of the `ticks` ticks it resumes the controller with `&world` and prints
   `tick <i> <temp> <H|C|I>` (the tick from 0, the temperature before the command, and the command).
   It then applies the command: `Heat` adds 1 to `temp`, while `Cool` and `Idle` subtract 1. After the
   last tick it sets `stop`, resumes once more, and returns the result (or `-1` if the controller
   completes early or does not complete then).

The file starts with this head (keep it):

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
{ String } :: import("std/string");
{ panic } :: import("std/assert");

Session :: struct(user : String);
HandshakeError :: enum(BadGreeting, Refused, Denied);
World :: struct(temp : i32, target : i32, stop : bool);
Command :: enum(Heat, Cool, Idle);
derive(Command, Copy, Clone, Eq(Command));

// ---- your code ----
```

A harness is appended after your code. It calls only the three consumers:

```yo ignore
decode_all(&bytes)          // bytes : ArrayList(u8)
run_handshake(`ada`, &ok)   // ok : ArrayList(String)
simulate(i32(15), i32(20), i32(12))
```

Rules of this exercise:

- Write ONLY the head and your code to the output file (no `main`; the harness has it).
- You get ONE attempt. Do not run `yo check`, `yo compile`, `yo test`, `yo fmt` or any other command on
  your file, and do not read any file on disk. The only commands you may run are `yo context` (the
  language guide; read it first, Yo is not like any language you know) and `yo context <query>` lookups.
- Safe-mode Yo rejects `.unwrap()`; use `match`.
- When done, reply with one line: the path you wrote.
