# An element of an untyped constant table is another object than the table

**Severity:** S1 — silently wrong results: a write through the address of the table is not seen through the address of its element.

**Status:** fixed with the constant data of YIR (`v0295/const-data`). A regression of the object identity of v0.2.95 (`src/constant-object.yo`): v0.2.94 gives one object.

## Reproducer

```yo
{ println } :: import("std/fmt");
_NUMS :: [1, 2];
main :: (fn() -> unit)({
  (whole : *Array(i32, usize(2))) = unsafe(addr_of(_NUMS));
  (part : *i32) = unsafe(addr_of(_NUMS(usize(1))));
  println(if(unsafe(addr_of(whole.*(usize(1)))) == part, "one object", "two objects"));
});
export(main);
```

It prints `two objects`. The emitted C has two statics with the same content, `__yo_cptr_0` for the table and `__yo_cptr_1` for the element. With `Array(i32, usize(2))(i32(1), i32(2))` in place of `[1, 2]` it prints `one object`.

## Cause

The numbers of an untyped constant have no type of their own, so it is one object for each type it is lent at, and `constant_object_id` ends in the type of the whole constant. For the whole table that type is the place's, `Array(i32, 2)`. For an element, `constant_root_type` answered the type of the first aggregate on the path as the evaluator has it, `Array(comptime_int, 2)`. The two ids differ.

## Fix

`constant_root_type` gives the numbers of an untyped constant the type that the place has, whichever part of the constant the place is.

Tests: `tests/constant-object-identity.test.yo` ("The parts of an untyped table …"), and `tests/yir/dump/roots/object-ids.yo` for YIR.
