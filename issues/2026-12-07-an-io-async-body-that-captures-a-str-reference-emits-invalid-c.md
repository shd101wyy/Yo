# An `io.async` body that captures a `&str` reference emits invalid C

**Severity:** S2 — a valid program fails in the C compiler: an `io.async` closure that captures a `&str` (by
reborrow `{ s : &s.* }` or by copy `{ s }`) stores a `__yo_str *` where the frame field is a `__yo_str`.

- Filed: 2026-12-07 by lane v86-p2 (STD_RUST_ALIGNMENT P-2, http/url), with a stage 1 of develop `b9ce676e7` plus the
  regex and process/env groups, and with the v0.2.84 seed (same C errors).
- Status: open. `std/http/client.yo`'s `HttpClient.fetch`/`fetch_with` copy the URL into a `String` before the body,
  as the free `fetch`/`fetch_with` already did.

## Reproducer

```yo
{ String } :: import("std/string");
{ println } :: import("std/fmt");
greet :: (fn(name : &str, io : Io) -> Impl(Future(usize)))(
  io.async({ name : &name.* }(e : Io) => {
    name.len()
  })
);
main :: (fn(io : Io) -> unit)({
  n := io.await(greet("abc", io));
  println(`len ${n}`);
});
export(main);
```

```
tmp/sc.out.c:1444:29: error: assigning to '__yo_str' from incompatible type '__yo_str *'; remove &
tmp/sc.out.c:9104:67: error: indirection requires pointer operand ('__yo_str' invalid)
```

The same with `{ name }`. A `&String` parameter captured as `{ s : &s.* }` compiles (the http client did that before
its parameters became `&str`). In the http client the errors read `initializing 'const uint8_t *' with an expression
of type '__yo_str *'`.

## Root cause

Not traced. The capture of a reference whose referent is unsized (`str`, a fat pointer in C) is emitted as the
address of the capture (`&(__yo_v_name)`), the treatment of a thin `&T` capture, and read back with `*(...)`.

## Fix sketch

The async capture lowering should store a `&str` (and any fat reference: `&[T]`, `&Dyn(...)`) by value in the frame,
as the closure capture lowering does. Test: the reproducer as a language test printing `len 3`; then the two
`url_owned` copies in `std/http/client.yo` can go.
