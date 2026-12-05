# `yo fix --errors-as-values` drops a tuple tail's parentheses, omits the adapter's import, and misses a method reached through an `Rc`

**Severity:** S3 — the migration tool writes a program that fails `yo check` (shapes 1 and 2) or leaves a call unconverted with a report (shape 3); each site is easy to fix by hand, and the check or the report names it.

- Filed: 2026-12-05 by lane v84-e4b, moving the three shapes lane E-3c (ERRORS_AS_VALUES E-3c, #2275) recorded in `issues/fixed/2026-12-02-yo-fix-errors-as-values-leaves-code-after-a-converted-throw.md` when E-4b fixed that issue's own shape.
- Status: open. E-3c fixed its sites by hand while converting `std/net`, `std/crypto/tls`, `std/http` and `std/url`.

## Reproducer (shape 1)

```yo
{ Exception } :: import("std/error");
{ panic } :: import("std/assert");
{ println } :: import("std/fmt");

pair :: (fn(x : i32, exn : Exception) -> Tuple(i32, i32))({
  if(x < i32(0), {
    exn.throw(dyn(Box.new(`negative`)));
  });
  (x, x)
});

main :: (fn() -> unit)({
  p := pair(i32(1), Exception(throw : (e -> panic(e.to_string()))));
  println(&p.0);
});
export(main);
```

`yo fix tmp/fixme.yo --errors-as-values` rewrites the tail to `.Ok(x, x)`, and the result fails:

```text
error[E0605]: Failed to call the type. Too many members provided. Expected 1 arguments, got 2.
  --> tuple.yo:9:3
  |
9 |   .Ok(x, x)
  |   ^
```

## The three shapes

1. **A tuple tail loses its parentheses.** A body whose value is a tuple,
   `(usize(r), from)`, becomes `.Ok(usize(r), from)`, a two-argument variant
   call (E0605 "Too many members provided"). It must be `.Ok((usize(r), from))`.
   E-3c's sites: `UdpSocket.recv_from`'s two tails, `HttpServer._accept_request`.
2. **The adapter is inserted without its import.** A converted `io.async`
   body that keeps calling a handler-style callee starts with
   `e_exn := Exception(...)`, but the module's `{ ... } :: import("../error")`
   gains only `AnyError`; `std/http/wire.yo` then failed with E0401
   (`Variable "Exception" not found`).
3. **A method reached through an `Rc` is not rewritten.** In
   `std/http/server.yo`, `e.await(listener.*.accept(e), e_bundle)` and
   `e.await(listener.*.close(e), e_bundle)` (`listener : Rc(TcpListener)`) were
   reported as "a call of a converted function the rewrite does not reach"
   instead of becoming `try(e.await(listener.*.accept(e), e))`.

## A fourth shape (E-4c-2, 2026-12-05)

4. **A template string's literal text that spells the handler's name is
   reported as a use.** `src/module-manager.yo`'s `_reject_non_unit_main`
   holds the diagnostic text `` `… (for example: exn := Exception(throw :
   ((err) -> { unwind(()); }));).` ``. The run reported "the handler is used
   inside a template string's interpolation; rewrite that use by hand"
   (`module-manager.yo:2805`), exited 1, and kept an adapter in the converted
   definition that nothing uses. `_ev_template` searches the whole raw
   template token (`_ev_names(&raw, &ctx.h_name)`) instead of only its
   `${…}` interpolations. E-4c-2 dropped the unused adapter by hand. The fix
   is to search only the interpolations; the fixture gains such a string.

## Root cause

All three are in `src/fix-errors-as-values.yo`:

1. The tail walk wraps the tail with `_ev_wrap(st, a, b, ".Ok(", ")")`; for a
   parenthesized tuple the wrapped range ends up inside the tuple's own
   parentheses, so they are lost (the output is `.Ok(x, x)`). Not traced past
   the tail walk.
2. `_ev_import_any_error` adds only `AnyError` to the import that brings
   `Exception` or `IoExn`; when that import brings only `IoExn`, the
   `Exception(...)` of an inserted adapter has no binding.
3. Not traced: the call-site matcher does not resolve a method call whose
   receiver is `rc.*` to the converted definition.

## Fix

Not fixed. A fix keeps a tuple tail's parentheses (`.Ok((a, b))`), adds
`Exception` to the pick list with the adapter, and resolves the callee through
a `.*` receiver; the `fix-errors-as-values` cli-case's fixture gains one site
of each.
