# Two `asm_options` flags that contradict are accepted

**Severity:** S3 — one of two flags the program wrote is silently ignored

**Status:** FIXED 2026-12-25 on `v0295/asm-options-and-strings`: E0967. Regression test: "an option that another one
would discard is an error" in `tests/asm-operands.test.yo`.

Found 2026-12-25 beside the second `asm_options(…)` part. Reproduced with the released v0.2.93.

```yo
pragma(Pragma.AllowUnsafe);
{ println } :: import("std/fmt");

f :: (fn(x : i64) -> i64)(
  unsafe(asm("mov {1}, {0}", in(reg, x), out(reg, i64), asm_options(intel_syntax, att_syntax, volatile, pure)))
);
main :: (fn(io : Io) -> unit)({
  println(`${f(i64(8))}`);
});
export(main);
```

The program compiles without a message and prints `8`: `att_syntax` is ignored, so the template is read as Intel
syntax, and of `volatile` and `pure` the later one holds.

## Cause

`_parse_asm_options` (`src/evaluator/builtins/asm.yo`) checked only that each flag is known, and
`_parse_asm_options_for_codegen` (`src/codegen/exprs/asm.yo`) reads no `att_syntax` and lets the last of `pure` and
`volatile` win.

## Fix

`_parse_asm_options` refuses a flag whose opposite was already given (E0967).
