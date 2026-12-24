# `asm`: an `out` may share a register with an input, `lateout` may not (the names are swapped), and `{N}` counts operands in another order than the C compiler

**Severity:** S1 — silently wrong results: gcc returns 2 for `1 + 7`, and `{0}` naming an input written before an output reads the output

**Found**: 2026-12-23, rewriting `docs/en-US/INLINE_ASSEMBLY.md` against the
implementation. Checked with a stage 1 of develop `77d92f9f73`, x86_64 Linux.

## 1. `out` is `=`, `lateout` is `=&`

```yo
pragma(Pragma.AllowUnsafe);
{ println } :: import("std/fmt");
extern("c", abs : (fn(x : i32) -> i32));
main :: (fn() -> unit)({
  x := unsafe(abs(i32(-7)));
  r := asm("movl $1, {o}\n addl {a}, {o}", out("o", reg, i32), in("a", reg, x));
  println(&r);
});
export(main);
```

`yo compile e.yo --optimize 1 --cc gcc` prints `2`; `--cc clang` prints `8`.
With `lateout` in place of `out` both print `8`. The C is

```c
__asm__ __volatile__ (
    "movl $1, %[o]\n addl %[a], %[o]"
    : [o] "=r" (__asm_out_0)
    : [a] "r" (__yo_v_x)
```

GNU C's `=` lets the output share an input's register. In Rust, whose operand
names these are, `out` has a register of its own (`=&`) and `lateout` may share
one (`=`).

The other half: `lateout("o", "eax", i32), in("i", "eax", x)`, the case that
`lateout` exists for, is rejected by gcc ("‘asm’ operand has impossible
constraints or there are not enough registers").

**Cause**: `generate_asm` (`src/codegen/exprs/asm.yo`, "Output operand list")
gives `lateout` the prefix `=&`, `out` `=` and `inlateout` `+&`.

**Fix**: `out` → `=&`, `lateout` → `=`, `inout` → `+&`, `inlateout` → `+`. An
`out` and an `in` in one explicit register then need `lateout` (or `inout`),
as in Rust.

## 2. `{N}` is the position among all operands, `%N` is not

```yo
pragma(Pragma.AllowUnsafe);
{ println } :: import("std/fmt");
main :: (fn() -> unit)({
  x := i32(41);
  r := asm("movl {0}, {1}", in(reg, x), out(reg, i32));
  println(&r);
});
export(main);
```

prints `0`, expected `41`. `_transform_template` writes `{0}` as `%0`, and GNU C
numbers the outputs before the inputs, so `%0` is the output. A `const_val`
before another operand shifts the numbers too, because it is substituted into
the template and has no C operand: `asm("movl ${0}, {1}", const_val(i32(5)),
out(reg, i32))` fails in the C compiler with "invalid operand number in inline
asm string".

**Fix**: give every operand a generated C name (`[__yo_op0]`) and emit `{N}` as
`%[__yo_opN]`, or map N to the operand's index in the emitted lists.

## Test

`tests/asm.test.yo` lists outputs first everywhere, and in every block that
writes an output early it happens to get two registers. Add: the program of (1)
with an input that is a call's result, a block with the input first, and a
block whose `const_val` is first.

## Docs

`docs/{en-US,zh-CN}/INLINE_ASSEMBLY.md` describe the constraints as emitted
(§2 "Positions", §3 "An output that is written early"). The fixing PR rewrites
those two paragraphs.
