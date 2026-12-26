# `e.field` on an enum reads the one variant that declares `field`, whatever variant `e` holds: safe code reads a `String` out of integers

**Severity:** S1 — a program with no `unsafe` type-checks and reads (or writes) memory as a type it does not hold: a segmentation fault here.

**Status:** FIXED 2026-12-25 on `v0295/enum-field-access` (E0411). Regression test: the cli case
`a-payload-field-named-on-an-enum-is-e0411`.

- Filed: 2026-12-25, found while lowering the forms the builder of lowered bodies does not know (`tests/rc-cell.test.yo:354`, `tests/match-structs.test.yo:150`).
- Affects: the seed v0.2.93 (run) and develop `ca5ff5db39` (the code is unchanged there). 

## Reproducer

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

The same block had a second arm, for a value whose type carried a "selected variant": `e := E1.S(...)` gave the
binding a type that said `S`, and `e.s` read `S` with no test of the tag. A straight-line assignment replaced the
binding's type; a write through `&mut`, a second pass of a loop and the value of an `if` did not. Run with v0.2.93,
each of these printed 7, the `m` of an `N`, as the length of a `String`:

```yo ignore
mut(e) := E1.S(s : String.from("hi"));
put(&mut e); // stores an `N`
e.s.len()
```

```yo ignore
while(i < usize(2), i = (i + usize(1)), {
  println(e.s.len());
  e = E1.N(...);
});
```

```yo ignore
e := if(b, E1.S(...), E1.N(...));
e.s.len()
```

A third reader of the selected variant, the positional destructuring `_(a, b) := e`, emitted C that did not compile
when the payload had labels.

## Fix

The declared type decides. A field access on an enum with more than one variant is E0411, for a read, a write, a lend
and a compile-time value alike, and its help writes the `match`. An enum with one variant keeps the access: nothing else
can be there. In a call, a method with the field's name is the member. A destructuring of an enum value is E0411 for
every enum. `selected_variant_name` stays in the type of a constructor `E.V`, where the call reads it.
