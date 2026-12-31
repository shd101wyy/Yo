# The value of a C function in LLVM IR is called at its declared type, so a widened result is garbage

**Severity:** S3 — a wrong value with no diagnostic, but only behind `YO_BACKEND=auto`, which is not the default.

```yo ignore
W :: c_include("<ctype.h>", toupper : (fn(c : i32) -> i64));
widened :: (fn(c : i32) -> i64)({
  up := unsafe(W.toupper);
  up(c)
});
```

`widened(i32(-1))` is -1. Through LLVM IR it was another number: the header's function sets 32 bits of the result, and the
call through the value reads 64. `tests/c-function-value.test.yo`, "a C function with a widened result is converted
through its value", failed with `YO_BACKEND=auto`.

## Root cause

The C backend had this fault and got a thunk with the declared types
([the issue](2026-12-24-a-c-function-used-as-a-value-is-called-at-its-declared-type.md)). The LLVM printer asked C for the
address of the bare name (`_address_of`, `src/codegen/llvm/calls.yo`).

## Fix

`_address_of` asks for the same value as the C printer does (`CNames.c_function_value`): the name, or the thunk where the
header's type is another one.

Test: `widened` in the CLI case `backend-auto-links-ir-with-the-c-chunks`; the test above under `YO_BACKEND=auto`.
