# An array of `&str`, a simple enum or a `&Dyn` emits its wrapper typedef before its element's typedef (invalid C)

**Severity:** S2 — a valid program holding an array of string literals (`WORDS :: ["ac", "ad"]`), of a payload-free
enum or of `&Dyn(T)` references passes `yo check` and `yo compile` writes C that does not compile
(`unknown type name '__yo_str'`).

- Filed: 2026-12-18 by lane v91-gh-codegen, from GitHub issue #2526 (found by markdown-yo's crossnote port, porting
  linkify-it's TLD list as a `::` table). Seen on `yo` 0.2.89 and the v0.2.90 release.
- Status: fixed (see Fix).

## Reproducer

```yo
{ println } :: import("std/fmt");

WORDS :: ["ac", "ad"];

main :: (fn() -> unit)({
  println(`${WORDS.len()}`);
});

export(main);
```

```text
$ yo compile repro.yo -o prog
prog.c:917:3: error: unknown type name '__yo_str'
  917 |   __yo_str data[2];
yo: error: compile: C compiler failed (exit 1) on prog.c
```

The same happens for a runtime array of `&str` bindings (`[a, b]`), for an array of a payload-free enum
(`[Color.Red, Color.Green]`: `unknown type name '__yo_t_…'`, the enum's C name) and for an array of `&Dyn(T)`
references (`[d, d]`, the Dyn's fat-pointer struct).

## Root cause

`generate_type_declarations` (`src/codegen/types/generation.yo`) releases array wrappers through
`_drain_ready_array_wrappers`, which holds back a wrapper only while its element is one of the names in
`_deferred_decl_cnames` (the structs, complex enums and tuples the topological pass defines). Every other element
type is taken to be defined already. Three kinds of leaf typedef were emitted only after the first drain:

- the builtin `__yo_str` and `__yo_slice_t` (`generate_str_type_declaration`, called right after the drain);
- the simple enums (the "first pass", after that);
- the Dyn fat-pointer structs (`generate_dyn_forward_declarations`, just before the sorted structs).

So a wrapper whose element is one of them came out above its element's definition. `Array_uint8_t_32` was never hit
because `uint8_t` is a C type.

## Fix

The three leaf passes now run before the first drain: `__yo_str`/`__yo_slice_t`, then the simple enums, then the Dyn
forward declarations. Each depends only on C scalars, `void*` and a pointer to a forward-declared vtable, so nothing
they name is defined later. Every wrapper the drain then releases names a type that is already complete. A
nullable-pointer enum needs no move: a wrapper spells its element as the bare pointer.

Test: `tests/array.test.yo`, "an array of str, of a payload-free enum and of Dyn references declares its element
first". It compiles and runs a `::` array of string literals, a runtime `[&str, &str]`, `[Color.Red, Color.Green]`
and `[&Dyn, &Dyn]`. Before the fix the C compile failed with `unknown type name`.

A union named by value in a struct or an array wrapper has the same ordering problem through a different pass. It is
filed separately: `issues/fixed/2026-12-18-a-union-held-by-value-in-a-struct-is-emitted-after-the-struct.md`.
