# A computed `asm` template is emitted empty

**Severity:** S1 — the block does not run the instructions the program wrote, and nothing is reported

**Status:** FIXED 2026-12-25 on `v0295/asm-options-and-strings`. Regression test: "a template that is computed at compile
time is emitted" in `tests/asm-operands.test.yo`.

Found 2026-12-25 while looking for other places where the evaluator and codegen read an `asm` differently. Reproduced
with the released v0.2.93.

```yo
pragma(Pragma.AllowUnsafe);
{ println } :: import("std/fmt");

main :: (fn(io : Io) -> unit)({
  (mut(v) : i32) = i32(0);
  unsafe(asm("movl $3, {0}" + " # x", out(reg, v)));
  println(`${v}`);
});
export(main);
```

The program compiles without a message and prints `0`. The emitted statement is `__asm__ __volatile__ ("" : …)`.

## Cause

The evaluator takes every argument before the first operand or option as part of the template
(`_is_asm_subcall`, `src/evaluator/builtins/asm.yo`), and a concatenation is one. `generate_asm`
(`src/codegen/exprs/asm.yo`) ended the template at the first argument that is any call, then skipped that call as an
operand of no kind it knows. So every computed template, or part of one, was dropped.

## Fix

Codegen splits the arguments with the evaluator's own rule (`asm_is_part`), and a template argument without a
compile-time string is a fatal error of codegen instead of an empty template.
