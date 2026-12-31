# A union held by value in a struct is emitted after the struct (invalid C)

**Severity:** S2. A valid program with a struct that has a `union(...)` field passes `yo check`. `yo compile` then
writes C that does not compile: `unknown type name '__yo_t_…'`, the union's C name.

- Filed: 2026-12-18 by lane v91-gh-codegen, found next to GitHub #2526
  (`issues/fixed/2026-12-18-a-static-array-of-str-emits-its-wrapper-before-the-str-typedef.md`) while auditing which
  typedefs an array wrapper can name.
- Status: fixed 2026-12-31.

## Reproducer

```yo
{ println } :: import("std/fmt");
U :: union(a : i32, b : bool);
S :: struct(u : U, n : i32);
main :: (fn() -> unit)({
  s := S(u : U(a : 3), n : 1);
  println(`${s.n}`);
});
export(main);
```

```text
$ yo compile repro.yo -o prog
prog.c:1024:3: error: unknown type name '__yo_t_12638235579067283280'
 1024 |   __yo_t_12638235579067283280 __yo_v_u;
yo: error: compile: C compiler failed (exit 1) on prog.c
```

Seen with `yo` 0.2.89 and with the tree at `origin/integ/v0291` `4674428bd1`.

## Root cause

`generate_type_declarations` (`src/codegen/types/generation.yo`) defined unions in its fifth pass, below the structs, enums and tuples that
hold them, and declared no name for them before.

## Fix

A union is a node of the topological pass: a forward declaration, `typedef union X_union X;`, and its definition after the types of
its fields. The fifth pass emits only a union that is registered later.

## Test

`tests/union-fields.test.yo`: in a struct, in another union, as an enum's payload, as an array's element.
