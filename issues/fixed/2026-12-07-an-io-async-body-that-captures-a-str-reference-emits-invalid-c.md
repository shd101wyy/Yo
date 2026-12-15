# An `io.async` body that captures a `&str` reference emits invalid C

**Severity:** S2 — a valid program fails in the C compiler: an `io.async` closure that captures a `&str` (by
reborrow `{ s : &s.* }` or by copy `{ s }`) stores a `__yo_str *` where the frame field is a `__yo_str`.

- Filed: 2026-12-07 by lane v86-p2 (STD_RUST_ALIGNMENT P-2, http/url), with a stage 1 of develop `b9ce676e7` plus the
  regex and process/env groups, and with the v0.2.84 seed (same C errors).
- Status: fixed 2026-12-15 by lane v90-cgen-s2 (branch `v0290/cgen-s2`), with
  [`2026-12-15-a-gen-body-that-captures-a-str-reference-emits-invalid-c.md`](2026-12-15-a-gen-body-that-captures-a-str-reference-emits-invalid-c.md)
  (one root cause). Before the fix the reproducer below compiled: a body with no await is built by the closure
  literal's builder, which stored the fat pair already; a body that awaits (`e.await(sleep(u64(1), e))` before the
  read) still failed. The std workaround stays until `SEED_VERSION` carries the fix: `std/http/client.yo`'s
  `HttpClient.fetch`/`fetch_with` copy the URL into a `String` before the body, as the free `fetch`/`fetch_with`
  already did.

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

`_build_async_capture_struct_literal` (`src/codegen/exprs/async.yo`) stored every borrow entry of a capture list (a
reborrow `{ name : &name.* }`, or `{ name }` of a reference binding, which copies the reference) as `(&(<place>))`.
The field's C type for a `str` place is the fat pair `__yo_str` (decision 49), so the address of the parameter's pair
was a `__yo_str *` stored in a `__yo_str` (or, by brace elision, in its first member `const uint8_t *ptr`). The closure
literal's builder already stored the pair for an unsized place. Detail in the sibling doc.

## Fix

`borrow_capture_place_is_fat` (`src/codegen/utils/index.yo`), asked by both capture builders: a fat place's field is
the pair (`unsized_place_fat_code`). Test: `tests/io-async-capture-identity.test.yo`, "an awaiting io.async body
captures a &str parameter as the fat reference" (both capture spellings, an await that suspends before the read),
which failed in the C compiler before the fix. The two `url_owned` copies in `std/http/client.yo` can go once
`SEED_VERSION` carries the fix.
