# `yo fix --errors-as-values` leaves the statements after a converted `throw`, and the result does not check

**Severity:** S3 — the migration tool writes a program that fails `yo check`; the site is easy to fix by hand, and the check names it.

- Filed: 2026-12-02 by lane v84-e3 (ERRORS_AS_VALUES E-3), converting `std/process/command.yo` with the tool of E-2 (`src/fix-errors-as-values.yo`, built from `cfe828df9`).
- Status: open. E-3 fixed its three sites by hand (`Child.write_stdin`, `take_stdout`'s and `take_stderr`'s neighbours in `std/process/command.yo`).

## Reproducer

```yo
{ Exception } :: import("std/error");
{ IoError } :: import("std/sys/errors");
pick :: (fn(o : Option(i32), exn : Exception) -> i32)({
  fd := match(
    o,
    .Some(f) => f,
    .None => {
      exn.throw(dyn(Box.new(IoError.BadFileDescriptor)));
      i32(-1)
    }
  );
  fd + i32(1)
});
```

`yo fix tmp/fixme.yo --errors-as-values` writes

```yo ignore
    .None => {
      return(.Err(dyn(Box.new(IoError.BadFileDescriptor))));
      i32(-1)
    }
```

and `yo check` then reports

```text
error: The "return" keyword can only be used as the last expression.
```

## Cause

The rewrite turns `exn.throw(x)` into `return(.Err(x))` in place. A `throw`
statement may be followed by a value that only exists to give the arm its
type (the handler never resumes, but the old checker needed the arm typed);
`return` must be the last expression of its block (`src/evaluator/exprs/begin.yo`),
so the following statements make the rewrite invalid.

## Fix direction

When the rewritten `throw` is a statement followed by more statements in the
same block, drop the rest of the block (it is dead after the `return`), or
make the `return` the block's value when the block is an arm. A cli-case with
the reproducer goes with the fix.

## Three more shapes the rewrite gets wrong (E-3c, `std/net`, `std/http`)

Found converting `std/net`, `std/crypto/tls`, `std/http` and `std/url`; each fixed by hand there.

1. **A tuple tail loses its parentheses.** A body whose value is a tuple,
   `(usize(r), from)`, becomes `.Ok(usize(r), from)`, a two-argument variant
   call (E0605 "Too many members provided"). It must be `.Ok((usize(r), from))`.
   Sites: `UdpSocket.recv_from`'s two tails, `HttpServer._accept_request`.
2. **The adapter is inserted without its import.** A converted `io.async`
   body that keeps calling a handler-style callee starts with
   `e_exn := Exception(...)`, but the module's `{ ... } :: import("../error")`
   gains only `AnyError`; `std/http/wire.yo` then fails with E0401
   (`Variable "Exception" not found`).
3. **A method reached through an `Rc` is not rewritten.** In
   `std/http/server.yo`, `e.await(listener.*.accept(e), e_bundle)` and
   `e.await(listener.*.close(e), e_bundle)` (`listener : Rc(TcpListener)`) are
   reported as "a call of a converted function the rewrite does not reach"
   instead of becoming `try(e.await(listener.*.accept(e), e))`.
