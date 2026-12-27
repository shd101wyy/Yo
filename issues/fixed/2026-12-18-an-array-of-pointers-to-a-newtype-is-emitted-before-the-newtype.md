# An array of pointers to a newtype is emitted before the newtype typedef (invalid C)

**Status: FIXED** — does not reproduce in the code of v0.2.95 (re-checked 2026-12-27); fixed in v0.2.94 or earlier. Test: `tests/s2-triage.test.yo`.

**Severity:** S2. A valid program holding an array of pointers (`addr_of(x)`) to a newtype value passes
`yo check`. `yo compile` then writes C that does not compile: `unknown type name '__yo_t_…'`, the newtype's C
name.

- Filed: 2026-12-18 by lane v91-gh-codegen, found while auditing the array-wrapper ordering fix for GitHub #2526
  (`issues/fixed/2026-12-18-a-static-array-of-str-emits-its-wrapper-before-the-str-typedef.md`).
- Status when filed: open.

## Reproducer

```yo
{ println } :: import("std/fmt");
pragma(Pragma.AllowUnsafe);

Meters :: newtype(n : i32);

main :: (fn() -> unit)({
  mut(a) := Meters(n : i32(3));
  mut(b) := Meters(n : i32(4));
  xs := [addr_of(a), addr_of(b)];
  v := unsafe(xs(usize(1)).*.n);
  println(`${v}`);
});

export(main);
```

```text
$ yo compile repro.yo -o prog
repro.c:941:3: error: unknown type name '__yo_t_7813043730530672544'
  941 |   __yo_t_7813043730530672544* data[2];
yo: error: compile: C compiler failed (exit 1) on repro.c
```

Seen on `yo` 0.2.89 and on the tree at `v0291/gh-codegen` `9d0031cc70` with its fix for #2526.

## Root cause

`get_type_string` (`src/codegen/utils/index.yo`) spells an `Array(*T, N)` element as `T*` and registers the
wrapper. `_drain_ready_array_wrappers` (`src/codegen/types/generation.yo`) treats a pointer spelling as
READY: a pointer to an incomplete struct tag is legal C, and the element `child_type` is the pointer spelling
(`__yo_t_…*`), never a bare name in `_deferred_decl_cnames`, so the wrapper is emitted at the first drain.
That reasoning holds for a nominal struct whose forward declaration precedes the drain. A newtype is a
`typedef` over its single field (a C scalar here), with no forward declaration at all — its typedef is
emitted in the topological pass as a `typedef` line (`generate_struct_declaration`'s newtype arm), so the
wrapper precedes the typedef and fails C.

The same shape holds for any pointer to a type the pass defines only as a typedef (a newtype, or the
nullable-pointer enum alias).

## Direction

Either give a pointer element the pointee's deferred name (so the wrapper waits until the typedef lands), or
have the newtype and alias typedefs emitted in the leaf phase like `__yo_str`. The first is more general: a
wrapper's readiness must consider the C spelling's base name, not only an exact match in `_deferred_decl_cnames`.

## Test

To add with the fix: a `tests/ptr.test.yo` or `tests/array.test.yo` case that compiles and runs an array of
`addr_of` newtype values (the reproducer above), and the same for a pointer to a nullable-pointer enum alias.

## Re-check, 2026-12-27

The program in today's syntax. It prints `4`.

```yo
{ println } :: import("std/fmt");

Meters :: newtype(n : i32);

main :: (fn() -> unit)({
  mut(a) := Meters(n : i32(3));
  mut(b) := Meters(n : i32(4));
  xs := [unsafe(addr_of(a)), unsafe(addr_of(b))];
  v := unsafe(xs(usize(1)).*.n);
  println(`${v}`);
});

export(main);
```
