# The escapes of a string in an `asm` are decoded twice

**Severity:** S1 — the block does not run the instructions the program wrote, and nothing is reported

Found 2026-12-25 while filling the `asm` rows of the lowered IR. Reproduced with the released v0.2.93.

```yo
pragma(Pragma.AllowUnsafe);
{ println } :: import("std/fmt");

seven :: (fn() -> i32)(unsafe(asm("movl $7, {0} # a\\nmovl $9, {0}", out(reg, i32))));
main :: (fn(io : Io) -> unit)({
  println(`${seven()}`);
});
export(main);
```

`"\\n"` is a backslash and an `n`, so everything after `#` is a comment and the program prints `7`. It prints `9`: the
two characters reach the assembler as a newline, and the comment ends there. A directive with an escape of the
assembler's own (`.ascii "a\\n"`) is changed the same way.

## Cause

`evaluate_string_literal` (`src/evaluator/values/string.yo`) stores the decoded text in the `StrLit`. The readers of
`asm` and `global_asm` decode that value again: `_eval_comptime_str`, `evaluate_asm` and `evaluate_global_asm` in
`src/evaluator/builtins/asm.yo`, and `_cg_comptime_str` in `src/codegen/exprs/asm.yo`, each by
`decode_str_lit_escapes`.

The YIR builder (`_string_of`, `src/evaluator/yir-build/builtins.yo`) reads the value as it is, so its rows hold the
right text.

## Fix

Take the quotes off and decode nothing in the four places, with a language test: the program above prints `7`.
