# `size_of(T)` is 0 in a function that receives a compile-time array by value

**Severity:** S2 — a generic function called with a `::` array of string or integer literals reads 0 for the size of its own parameter.

Found by the layout assertions (`YO_LAYOUT_CHECK`) on `tests/array.test.yo`, `basic`, `comptime`,
`comptime-overflow`, `comptime-slots` and `unsafe-operand`.

```yo
{ println } :: import("std/fmt");
WORDS :: ["ac", "ad"];
NUMS :: [1, 2];
id :: (fn(generic(T : Type), x : T) -> usize)(size_of(T));
main :: (fn(io : Io) -> unit)({
  println(`${id(WORDS)} ${id(NUMS)} ${id("ab")} ${id(i32(3))}`);
});
export(main);
```

Prints `0 0 16 4`. 32, 8, 16 and 4 are the sizes of the four parameters in the emitted C.

## Root cause

A string literal given to a parameter of type `T` is converted to its run-time type first, so `id("ab")` has
`T = str`. An array of them is not: `id(WORDS)` has `T = Array(comptime_str, 2)`, a type that exists at compile time
only. The C backend spells its element `__yo_str` (`get_type_string`, `src/codegen/utils/index.yo`) and passes
`Array___yo_str_2`, 32 bytes. `get_size_of_type` (`src/types/utils.yo`) answers 0 for `comptime_str`, so 0 for the array;
`align_of` answers 1 where C has 8. `NUMS` is the same with `Array(comptime_int, 2)` and `Array_int32_t_2`, and so is a
tuple of compile-time values.

The containers of `std` do not reach it: `ArrayList(T).new()`, `Box.new` and `Rc.new` refuse the type ("Expected
"comptime" for compile-time known value binding", "a cell's payload is a run-time value"). A function that allocates
`size_of(T)` bytes itself, with unsafe code, writes past its block.

## Direction

Convert the array as the scalar is: infer `T = Array(str, 2)` for a run-time parameter, or refuse the call as
`ArrayList(T).new()` does. Then `_type_assertions` (`src/codegen/types/layout-check.yo`) can compare compile-time types
again: it skips them because of this bug.

## Fix (2026-12-28)

An array or a tuple of compile-time values given to a type parameter takes its run-time element types, as a number
or a string does (`_run_time_aggregate_type`, `src/evaluator/calls/helper.yo`): `id(WORDS)` has
`T = Array(str, 2)`.

Test: `tests/array.test.yo`, "a compile-time array given to a type parameter has its run-time size".
