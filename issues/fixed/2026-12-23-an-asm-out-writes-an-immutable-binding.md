# `asm(…, out(reg, x))` writes a binding that is declared without `mut`

**Severity:** S2 — the immutability of a binding (E0917, decision 47) has a hole; only a file with `Pragma.AllowUnsafe` can reach it

**Found**: 2026-12-23, x86_64 Linux, a stage 1 of develop (0.2.92).

**Status:** fixed 2026-12-30 (v0.2.99). Test: `tests/asm-operands.test.yo`.

```yo
pragma(Pragma.AllowUnsafe);
{ println } :: import("std/fmt");
main :: (fn() -> unit)({
  x := i32(0);
  asm("movl $7, {x}", out("x", reg, x));
  println(&x);
});
export(main);
```

prints `7`. `x = i32(7);` in the same place is E0917.

**Cause**: `_parse_operand` (`src/evaluator/builtins/asm.yo`, "Variable-target
mode") looks the variable up and never asks whether it is writable.

**Fix**: hold an initialized target to the rule of an assignment
(`src/evaluator/exprs/assignment.yo`, E0917). An uninitialized one
(`x : i32;`) is initialized by the block and needs no `mut`.
`tests/asm.test.yo` ("Test asm variable target output") then declares
`mut(x)`.

## Test

`comptime_expect_error` of the program above beside the two accepted forms, in
`tests/asm-operands.test.yo`.
