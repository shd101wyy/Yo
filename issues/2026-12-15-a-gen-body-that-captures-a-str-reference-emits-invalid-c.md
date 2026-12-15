# A `gen` or `coro` body that captures a `&str` parameter emits invalid C

**Severity:** S2 — a valid program fails in the C compiler: a `gen` (or `coro`) closure whose capture list names a `&str`
parameter stores `&(param)`, a `__yo_str *`, in a capture field the frame types as `const uint8_t *`.

- Filed: 2026-12-15 by lane v90-docs, found while checking the examples of `docs/en-US/GENERATORS.md` on the v0.2.89
  integration chain (`f06953731`).
- Status: open. The same family as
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

Not traced. The capture of a reference whose referent is unsized (`str`, a fat pointer in C) is emitted as the address
of the parameter, the treatment of a thin `&T` capture, as in the `io.async` sibling.

## Fix sketch

Store a fat reference (`&str`, `&[T]`, `&Dyn(...)`) by value in the capture field, as a closure's capture lowering
does. Test: the reproducer as a language test in `tests/generators.test.yo`, plus the `coro` twin in
`tests/coroutines.test.yo`; both fail in the C compiler before the fix.
