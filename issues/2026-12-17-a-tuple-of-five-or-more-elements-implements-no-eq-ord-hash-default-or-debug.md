# A tuple of five or more elements implements no `Eq`, `Ord`, `Hash`, `Default` or `Debug`

**Severity:** S3 — tuples of 2 to 4 elements have the five impls since v0.2.91; a wider tuple cannot be compared,
hashed, defaulted or debug-printed, and cannot sit in a struct that derives one of them. A struct is the workaround.

- Filed: 2026-12-17 by the v0.2.91 integrator, the remainder of
  `issues/fixed/2026-12-16-tuples-implement-no-eq-ord-hash-default-or-debug.md` (the language-feature gap audit's G2),
  which `v0291/std-filler` fixed for arities 2 to 4.
- Status: open.

## Reproducer

`tmp/fixme.yo`:

```yo
{ assert } :: import("std/assert");
main :: (fn() -> unit)({
  a := (i32(1), i32(2), i32(3), i32(4), i32(5));
  b := (i32(1), i32(2), i32(3), i32(4), i32(5));
  assert(a == b, "a tuple of five elements is Eq");
});
export(main);
```

`yo check tmp/fixme.yo --std-path ./std`, a stage 1 of the v0.2.91 integration chain (`integ/v0291`), 2026-12-17:

```text
error[E0601]: Cannot unify incompatible types:
Expected: "bool"
Given: "unit"
  --> tmp/fixme.yo:5:12
  |
5 |   assert(a == b, "a tuple of five elements is Eq");
  |            ^^
```

(The misleading E0601 is `issues/fixed/2026-12-16-a-tuple-comparison-without-an-eq-impl-is-e0601-expected-bool-given-unit.md`.)

## Root cause

A tuple's type is `Tuple(0 : T0, 1 : T1, …)`, one type per arity, and an `impl` header cannot be written over an
arbitrary arity, so std writes the impls per arity: `Clone` to 12, the five traits to 4 (`std/prelude.yo`,
`std/fmt/display.yo`). The recommended fix is a compiler builtin that supplies the impls for every arity from the
field walker `derive` uses, each impl requiring the trait of every element, ahead of more per-arity impls.

## Test

Lands with the fix: rows in `tests/tuple-trait-impls.test.yo` over a tuple of five and of eight elements (equality,
order, a `HashMap` key, `Default`, `Debug`), and a negative row: an element without the trait reports E0602 naming it.
