# An `asm` operand ignores an argument after its value

**Severity:** S3 — a mistake in the operand is not reported

**Status:** FIXED 2026-12-25 on `v0295/asm-options-and-strings`: E0967. Regression test: "an argument after the value
of an operand is an error" in `tests/asm-operands.test.yo`, and the cli case `asm-argument-after-the-value-is-an-error`.

Found 2026-12-25 while filling the `asm` rows of the lowered IR. Reproduced with the released v0.2.93.

```yo
pragma(Pragma.AllowUnsafe);
{ println } :: import("std/fmt");

three :: (fn(x : i32, y : i32) -> i32)(unsafe(asm("movl {0}, {1}", in(reg, x, y), out(reg, i32))));
main :: (fn(io : Io) -> unit)({
  println(`${three(i32(1), i32(2))}`);
});
export(main);
```

`in(name?, place, value)` has no name here, so `y` is an argument the form does not have. The program compiles without
a message, prints `1`, and `y` is neither evaluated nor type checked.

## Cause

`_parse_operand` (`src/evaluator/builtins/asm.yo`) accepts one to three arguments and reads a name, a place and a value
from the front; it never asks whether arguments are left. `_parse_special_operand` has the same gap for a `const_val`
or a `sym` with two arguments of which the first is no string.

## Fix

`_check_nothing_follows` (`src/evaluator/builtins/asm.yo`) refuses the argument after the value, for every operand kind
(E0967). Too many arguments (`expects 1 to 3 arguments`) carry the same code.
