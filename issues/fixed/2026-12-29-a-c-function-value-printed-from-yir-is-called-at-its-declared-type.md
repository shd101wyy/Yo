# A C function's value printed from YIR is called at its declared type

**Severity:** S2 — wrong value under `YO_EMIT_VIA=auto|yir` only: a C function declared with a wider result than its header's is called through a pointer of the declared type. The default emitter is right.

**Status:** fixed (v0.2.97). Found 2026-12-29 by the starts-and-waits piece of the frames step (`plans/backlog/LOWERED_IR.md` §14.4, F3), whose list runs `tests/c-function-value.test.yo` under `auto`. Batch 13's compiler, without F3, shows it too.

## Reproducer

```yo
{ assert } :: import("std/assert");
W :: c_include("<ctype.h>", toupper : (fn(c : i32) -> i64));
main :: (fn() -> unit)({
  up := unsafe(W.toupper);
  assert(up(runtime(i32(-1))) == i64(-1), "through a variable");
});
export(main);
```

With `YO_EMIT_VIA=auto`: `through a variable (at tmp/wide.yo:7:3)`, exit code 134.

## Cause

The tree emitter writes the value of a C function with `c_function_value_code`: `_Generic` picks the function itself where the types agree, else a thunk that calls it as a direct call does (`issues/fixed/2026-12-24-a-c-function-used-as-a-value-is-called-at-its-declared-type.md`). `function_address` (`src/codegen/yir/constants.yo`) wrote the C name.

## Fix

`function_address` asks the program for the value (`CNames.c_function_value`), which is `c_function_value_code`.

## Tests

The `wide` line of `tests/cli-cases/emit-via-yir-leaves-no-function`, and `tests/c-function-value.test.yo` under `YO_EMIT_VIA=auto`.
