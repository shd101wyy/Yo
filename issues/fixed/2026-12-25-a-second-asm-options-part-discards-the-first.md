# A second `asm_options(…)` part discards the first

**Severity:** S1 — the block does not run the instructions the program wrote, and nothing is reported

**Status:** FIXED 2026-12-25 on `v0295/asm-options-and-strings`: a second `asm_options(…)` is E0967. Regression test:
"an option that another one would discard is an error" in `tests/asm-operands.test.yo`.

Found 2026-12-25 while filling the `asm` rows of the lowered IR. Reproduced with the released v0.2.93.

```yo
pragma(Pragma.AllowUnsafe);
{ println } :: import("std/fmt");

f :: (fn(x : i64) -> i64)(
  unsafe(asm("mov {1}, {0}", in(reg, x), out(reg, i64), asm_options(intel_syntax), asm_options(nomem)))
);
main :: (fn(io : Io) -> unit)({
  println(`${f(i64(8))}`);
});
export(main);
```

The program compiles without a message and prints `0` (the output register is never written: the template is read as
AT&T syntax, `mov source, target`). With `asm_options(intel_syntax, nomem)` in one part it prints `8`.

`docs/en-US/INLINE_ASSEMBLY.md` §1 says that operands and options may be mixed and does not say that one part
replaces another; `clobber(…)` parts add up.

## Cause

Both readers keep the last part alone: `noreturn = try(_parse_asm_options(&arg))` in `evaluate_asm`
(`src/evaluator/builtins/asm.yo`) and `opts = _parse_asm_options_for_codegen(&arg)` in `generate_asm`
(`src/codegen/exprs/asm.yo`). So `asm_options(noreturn), asm_options(nomem)` is typed as a block that returns.

The YIR builder (`_lower_asm`, `src/evaluator/yir-build/builtins.yo`) keeps the last part as well, because the type of
the `asm` is the evaluator's.

## Fix

A second `asm_options(…)` part is refused (E0967), and one part lists every flag. Refusing was chosen over joining the
parts: the block then says its options in one place, and no rule is needed for what two parts mean together
(`pure` and `volatile` would depend on their order). `clobber(…)` parts keep adding up: each is a list, and the manual
now says so. `evaluate_asm` (`src/evaluator/builtins/asm.yo`) refuses the second part; codegen and the YIR builder see
one.
