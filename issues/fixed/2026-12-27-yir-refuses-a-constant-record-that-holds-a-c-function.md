# YIR refuses a body that reads a constant record with a C function in it

**Severity:** S3 — a body has no lowered form: under `YO_YIR=all` the compile ends with a fault. Without the knob nothing changes, the C is right.

**Status:** fixed (v0.2.96)

## Reproducer

```yo
C :: c_include("<ctype.h>", toupper : (fn(c : i32) -> i32));
TABLE :: .{ up : unsafe(C.toupper) };
main :: (fn() -> unit)({
  _r := (TABLE.up)(runtime(i32(97)));
});
export(main);
```

`YO_YIR=dump yo check main.yo`:

```
[yir] fault V1: body main.yo:3:24#163192: constant 0 (struct_main_TABLE_r0c10_n0(up: <unknown: fn(c : i32) -> i32>)) of type struct(up : fn(c : i32) -> i32) has no data at the body
```

A Yo function in the field has no fault, and neither has a constant that is the C function itself (`(comptime(HELD) : F) = unsafe(C.toupper)`).

## Root cause

The compile-time value of a C function is an `UnknownVal` of the function's type: only its type says which function it is. `_datum` (`src/evaluator/yir-build/static-data.yo`) makes a `DataKind.Func` row of a `FuncVal` and answers `Missing("a value that is not known")` for every `UnknownVal`. The record then has no data, which V1 refuses.

## Fix

In `_datum`, an `UnknownVal` whose type is the type of an extern function is a `DataKind.Func` row of that function, as an operand that names a C function is already (`tests/yir/dump/calls/externs.yir`). Golden: the reproducer in `tests/yir/dump/roots/const-data.yo`.

## Fix (2026-12-27)

`_datum` (`src/evaluator/yir-build/static-data.yo`) makes a `DataKind.Func` row of a compile-time `UnknownVal` whose
type names an extern function, through `extern_row` (`src/evaluator/yir-build/calls.yo`), which an operand that names
a C function uses too.

Test: `tests/yir/dump/roots/const-data.yo` and its golden (`tests/internal/yir-build-roots.test.yo`).
