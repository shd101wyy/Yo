# A `gen` or `coro` body that captures a `&str` parameter emits invalid C

**Severity:** S2 — a valid program fails in the C compiler: a `gen` (or `coro`) closure whose capture list names a `&str`
parameter stores `&(param)`, a `__yo_str *`, in a capture field the frame types as `const uint8_t *`.

- Filed: 2026-12-15 by lane v90-docs, found while checking the examples of `docs/en-US/GENERATORS.md` on the v0.2.89
  integration chain (`f06953731`).
- Status: fixed 2026-12-15 by lane v90-cgen-s2 (branch `v0290/cgen-s2`), with the `io.async` sibling; one root cause.
  The same family as
  [`2026-12-07-an-io-async-body-that-captures-a-str-reference-emits-invalid-c.md`](2026-12-07-an-io-async-body-that-captures-a-str-reference-emits-invalid-c.md)
  (an `io.async` closure); a `&String` parameter captured the same way compiles. The docs capture a `String` or a
  `&String`.

## Reproducer

`issues/repros/2026-12-15-gen-captures-a-str-reference.yo`:

```yo
{ assert } :: import("std/assert");
words :: (fn(a : &str) -> Impl(Iterator(Item := usize)))(
  gen({ a }() => {
    yield(a.len());
  })
);
main :: (fn() -> unit)({
  mut(g) := words("abc");
  assert(g.next() == Option(usize).Some(usize(3)), "3");
});
export(main);
```

```
b2.out.c:2346:66: error: incompatible pointer types initializing 'const uint8_t *' (aka 'const unsigned char *') with an expression of type '__yo_str *' [-Werror,-Wincompatible-pointer-types]
```

The emitted constructor is `__yo_gen0.__capture = (...){.__yo_v_a = (&(__yo_v_a))};` with `__yo_v_a` a `__yo_str`.
`yo check` passes.

## Root cause

A capture-list entry that borrows (`{ a : &a.* }`, or `{ a }` of a reference binding, which copies the reference,
VERDICTS-44 R-CAP-1) is a `CaptureFieldInit` with `is_borrow`, and its field type is `*(place type)`. For a `str` place
that field's C type is the fat pair `__yo_str` (decision 49), and the body reads it as one (`__capture.a.len`).
`_build_async_capture_struct_literal` (`src/codegen/exprs/async.yo`), which builds the capture struct of a `gen`/`coro`
frame (`generate_gen_expr`, `src/codegen/exprs/gen.yo`) and of an `io.async` future (its state-machine constructor and
a fused await site), stored every borrow entry as `(&(<place>))`. For an unsized place that is the C address of the
parameter's own pair, a `__yo_str *`; C reads the initializer `{ .a = <pointer> }` of a struct field by brace elision
as the initializer of the pair's first member, `const uint8_t *ptr`, hence the message. The closure literal's builder
(`generate_closure_construction`, `src/codegen/exprs/closures.yo`) already stored the fat pair for such a place; the
async builder never asked.

A no-await `io.async` body is built by the closure builder, so it compiled; the sibling issue's reproducer (no await)
has compiled since then, and an awaiting body still failed.

## Fix

One predicate, `borrow_capture_place_is_fat(place_ty)` (`src/codegen/utils/index.yo`): the place is unsized or is a
reference to an unsized pointee read as its place. Both capture builders ask it; a fat place's field is
`unsized_place_fat_code(<place>)`, the pair the place was read through, and a sized place's is still its address.

Tests: `tests/generators.test.yo` ("a generator captures a &str parameter as the fat reference", `{ a }` and
`{ a : &a.* }`), `tests/coroutines.test.yo` ("a coroutine captures a &str parameter as the fat reference") and
`tests/io-async-capture-identity.test.yo` ("an awaiting io.async body captures a &str parameter as the fat reference");
each failed in the C compiler with a stage 1 of develop `239c917dc` and passes with the fix.
