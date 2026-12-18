# A union held by value in a struct is emitted after the struct (invalid C)

**Severity:** S2. A valid program with a struct that has a `union(...)` field passes `yo check`. `yo compile` then
writes C that does not compile: `unknown type name '__yo_t_…'`, the union's C name.

- Filed: 2026-12-18 by lane v91-gh-codegen, found next to GitHub #2526
  (`issues/fixed/2026-12-18-a-static-array-of-str-emits-its-wrapper-before-the-str-typedef.md`) while auditing which
  typedefs an array wrapper can name.
- Status: open.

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

`generate_type_declarations` (`src/codegen/types/generation.yo`) defines unions only in its fifth pass
(`generate_union_declaration`). That pass runs after the topologically sorted structs, enums and tuples and after the
array wrappers. A union gets no forward declaration and no node in the dependency graph, because
`typedef union { … } X;` is anonymous and cannot be forward-declared. So every aggregate that holds a union by value
is emitted above the union's definition. That covers a struct field, an enum payload, a tuple element, and an array
wrapper's `data` once a union array can be written.

A union array cannot be written at the moment: `[U(a : 1), U(a : 2)]` is E0901 ("cannot copy … `Array(U, 2)` is
move-only"), a separate question. So only the struct, enum and tuple shapes are reachable.

## Direction

Make a union a node of the topological pass like a struct. Emit it named (`typedef union X_union X;` among the forward
declarations, then `union X_union { … };`), give it the by-value dependencies of its fields, put its name in
`_deferred_decl_cnames`, and drop it from pass 5.

## Test

To add with the fix: a case in `tests/` that compiles and runs a struct with a union field (the reproducer above), and
an enum payload of a union.
