# `e.field` on an enum reads the one variant that declares `field`, whatever variant `e` holds: safe code reads a `String` out of integers

**Severity:** S1 — a program with no `unsafe` type-checks and reads (or writes) memory as a type it does not hold: a segmentation fault here.

- Filed: 2026-12-25, found while lowering the forms the builder of lowered bodies does not know (`tests/rc-cell.test.yo:354`, `tests/match-structs.test.yo:150`).
- Affects: the seed v0.2.93 (run) and develop `ca5ff5db39` (the code is unchanged there). Status: open, needs a ruling.

## Reproducer

[`issues/repros/2026-12-25-a-field-of-one-variant-is-read-from-an-enum-that-holds-another.yo`](repros/2026-12-25-a-field-of-one-variant-is-read-from-an-enum-that-holds-another.yo):

```yo
{ String } :: import("std/string");
{ println } :: import("std/fmt");
E1 :: enum(N(n : usize, m : usize, k : usize, l : usize), S(s : String));
rd :: (fn(c : &E1) -> usize)({
  t := &c.s;
  t.clone().len()
});
main :: (fn() -> unit)({
  e := E1.N(n : usize(4096), m : usize(7), k : usize(9), l : usize(3));
  println(`${rd(&e)}`);
});
export(main);
```

`yo compile` accepts it and the program ends with `Segmentation fault` (rc 139).

## Expected and actual

Expected: an error at `c.s`: `c` may hold another variant, and a payload is reached by `match`. Actual: no diagnostic, and the C is `(*c).data.S.s`, with no test of the tag.

## Root cause

`src/evaluator/exprs/property-access.yo`, the enum branch of the property access, case "No selected variant": the property is resolved "against the variant that declares it, when exactly one does", and "the programmer asserts the active variant; codegen emits the unchecked field access" (`_enum_field_access` in `src/codegen/exprs/property-access.yo`). It was written for a `ref(enum)` parameter, before raw operations had to stand inside `unsafe(...)`. The access is a downcast nothing checks.

## Proposed fix

Refuse the access with an error code when the enum has more than one variant and no selected variant is known, and name `match` in the help. An enum with ONE variant keeps it: nothing else can be there. The tests that use the form (`tests/rc-cell.test.yo`, `tests/match-structs.test.yo`) then state the variant with a `match`. The alternatives are a panic on another tag, or the form inside `unsafe(...)` only.

The builder of lowered bodies counts the form as `unlowered: .` until this is decided, so no body with it can be emitted or proved.
