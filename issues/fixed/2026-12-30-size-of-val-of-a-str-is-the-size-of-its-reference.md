# `size_of_val` of a `&str` is the size of the reference

**Severity:** S1. A silently wrong number: 16 for every string. `size_of_val` of a `&[T]` is right.

```yo
{ println } :: import("std/fmt");
main :: (fn() -> unit)({
  (s : &(str, static)) = "abc";
  n := size_of_val(s);
  println(&n);
});
export(main);
```

`yo compile` with `YO_EMIT_VIA=tree`, the only printer until v0.2.97, gives a program that says `16`. The string has 3 bytes, and the
program printed from the lowered body (`YO_EMIT_VIA=yir`) says `3`. Nothing in std asks for the size of a `str` today:
`Box(T).clone` and `Box`'s release do for any unsized `T`, but no safe function makes a `Box(str)`.

## Root cause

The old printer measures an unsized value by its kind (`src/codegen/exprs/sizeof.yo`): a slice by its length, a `Dyn` by its
vtable, a struct by its tail. It has no case for `str` and takes the size of the C type, the fat pointer. The printer of
lowered bodies measures a `str` by its length (`_of_value`, `src/codegen/yir/ops.yo`).

## Fixed

The old printer measures a `str` by its length too, and its alignment is a byte's. Test: `tests/unsized-pointers.test.yo`, "a &str is
measured by its bytes"; the test after it holds a slice and a `Dyn`, which were right.
