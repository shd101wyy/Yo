# One `asm` in Intel syntax makes the C compiler read every other `asm` of the program as Intel syntax

**Severity:** S2: a wrong result that nothing reports, in a program with inline assembly in both syntaxes.

**Status:** fixed (v0.2.100): through C such a program is an error (E1516). Test: `tests/cli-cases/asm-in-two-syntaxes-is-refused-through-c/`.

## Reproducer

```yo
{ println } :: import("std/fmt");
copy :: (fn(x : i32) -> i32)(unsafe(asm("mov {1}, {0}", out(reg, i32), in(reg, x))));
other :: (fn() -> i32)(unsafe(asm("mov {0}, 43", out(reg, i32), asm_options(intel_syntax))));
main :: (fn() -> unit)(println(`${copy(i32(7))} ${other()}`));
export(main);
```

On x86-64 with v0.2.99, `yo compile both.yo --optimize 2` printed `0 43`, or another number for the first one. The same program printed `7 43` with `--backend llvm`.

## Root cause

An `asm` with `asm_options(intel_syntax)` made `src/cli.yo` pass `-masm=intel`, which holds for the whole C file. `copy` is in AT&T syntax, where the source comes first. `mov {1}, {0}` is an instruction in Intel syntax too, with the destination first, so the C compiler accepted it and the output register was never written. A block that is no instruction in Intel syntax (`movl $7, {0}`) was an error of the C compiler, in the C and not in the program. That is why `tests/asm.test.yo` and `tests/asm-operands.test.yo` did not compile in one binary.

## Fix

The C printer records where the first x86 `asm` of each syntax is, and a `global_asm` counts as AT&T. A C file with both is E1516, which names the two places (`check_asm_dialects`, `src/codegen/codegen-c.yo`). An `asm` without an instruction counts as neither, and one in a function that the program does not use is not in the C.

An `asm` in LLVM IR has its syntax beside it (`inteldialect`), so the LLVM backend needs no flag and refuses nothing. The C half of such a build has no `asm` statement: a function without IR is E1510, and the only statements left to C are the initializers of module-level bindings, where the evaluator refuses an `asm`. A `global_asm` is in the C half, in AT&T syntax, and `-masm=intel` is not passed.

The flag is also no longer passed for a target that is not x86, and it is decided again for each compile of one process.
