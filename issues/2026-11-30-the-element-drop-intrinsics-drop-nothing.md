# The element-drop intrinsics drop nothing

**Severity:** S3: `__yo_drop_array_element(a, i)` and `__yo_drop_tuple_element(t, i)` compile to a C comment for every element that needs a drop. Both are unsafe-only intrinsics with no caller in `src/` or `std/`, so no program in the tree loses a drop; a user's unsafe code that calls one and then forgets the aggregate leaks the element.

**Status:** OPEN. Found 2026-11-30 by the v0.2.82 needs-drop-renames lane, on develop `0eace61eb` with the v0.2.81 seed.

## Reproducer

```yo
pragma(Pragma.AllowUnsafe);
{ println } :: import("std/fmt");
{ String } :: import("std/string");
main :: (fn() -> unit)({
  words := [String.from("a"), String.from("b")];
  __yo_drop_array_element(words, usize(0));
  pair := (String.from("x"), i32(1));
  __yo_drop_tuple_element(pair, usize(0));
  println("done");
});
export(main);
```

`yo compile tmp/fixme.yo --emit-c --skip-c-compiler` emits, where the two drops should be:

```c
  // No drop function for array element type;
  ...
  // No drop function for tuple element type;
```

The program runs clean under ASan only because nothing ran: `words` and `pair` still drop every element at scope end.

## Root cause

`generate_yo_drop_array_element` and `generate_yo_drop_tuple_element` (`src/codegen/exprs/rc-fns.yo`) lower a nested array (and a nested tuple) element inline, and for any other element looked up a per-type `___drop` method. No such method was ever registered. The compiler's drop glue is registered under a different label (`__yo_drop_glue`, before that `___dispose`), and the inline lowering is `generate_drop_code_for_value`. So the lookup always fell through to the comment. The needs-drop-renames lane deleted the dead lookup and kept the comment, which leaves the output unchanged.

## Fix direction

Lower the element through `generate_drop_code_for_value` on the element's access expression (`(a).data[i]`, `(t)._i`), as the nested-tuple arm already does. Then decide what the intrinsics are for: they have no caller, so they could also be deleted.

A test with the fix: the reproducer with a `Drop` element type that counts its drops, asserting one drop right after the intrinsic.
