# YIR refuses a `cond` over `global_asm` at the top level of a module

**Severity:** S3 — a false fault of the lowered IR's survey (`YO_YIR=survey` or `all`); nothing changes with the knob off

**Fixed (2026-12-31):** `YO_YIR=survey` reports no fault for it with yo-b1c (961fe83f18); the repairing commit was not identified. Pinned by the CLI case `yir-survey-finds-no-fault-in-global-asm-or-a-computed-result-type`.

Found 2026-12-25 with a stage 1 of `v0294/ir-asm-rows` (c46084309b): `YO_YIR=survey <stage-1> check
tests/asm-operands.test.yo --std-path ./std` counts two refused bodies.

```yo
{ arch, Arch } :: import("std/process");
cond(
  (arch == Arch.X86_64) => global_asm(".globl my_answer", "my_answer:", "  movl $42, %eax", "  ret"),
  true => ()
);
```

```text
[yir] fault module-statement: body tests/asm-operands.test.yo:13:1#365771: a statement at the top level of a module that nothing records, so the program would never run it: the evaluator should have refused it at tests/asm-operands.test.yo:13:1
```

This is the form `docs/en-US/INLINE_ASSEMBLY.md` §7 documents. The evaluator picks the arm and records the text
(`record_global_asm`, `src/expr-info.yo`), and the program runs right.

## Cause

`module_statement_kind` in `src/evaluator/yir-build/roots.yo` finds that no initializer records the statement, that `cond` is
no head without a step, and that its value is not known, and calls it lost. It does not ask whether the statement's
taken arm is a `global_asm`, which is emitted from its own table.

## Fix

A `cond` or an `if` over compile-time tests whose taken arm is a `global_asm` (or `()`) runs nothing: `Nothing`. The
fixture is `tests/asm-operands.test.yo` under `YO_YIR=survey`, or a program in `tests/internal/yir-build-roots.test.yo`.
