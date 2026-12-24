# Arithmetic on the C integer types is not checked

**Severity:** S1 — `a + b` on two `int` values wraps silently where the manual promises the abort, so a
program computes with a wrong number; `a / b` with a zero divisor dies of a bare SIGFPE, without the
message or the source position.

**Found by:** the `builtins` family of the YIR builder (lane v94-ir-builtins, 2026-12-24), reading every
guard site of the emitter.

`docs/en-US/SYNTAX.md` says of overflow in `+`, `-`, `*`: "Applies to every integer width, signed and
unsigned". The C interop types (`char`, `short`, `ushort`, `int`, `uint`, `long`, `ulong`, `longlong`, `ulonglong`)
have the operators, and none of the checks.

## Reproducer

```yo
{ println } :: import("std/fmt");
main :: (fn() -> unit)({
  a := int(2147483647);
  b := int(1);
  println(`sum ${i32(a + b)}`);
  u := uint(0);
  println(`usub ${u32(u - uint(1))}`);
});
export(main);
```

## Observed

A stage 1 of develop (v0.2.93 in progress), Linux x86_64:

```text
sum -2147483648
usub 4294967295
```

and rc 0. The same program with `i32` aborts:

```text
integer addition overflow (at ci32.yo:5:11)
```

`int(1) / int(0)` ends with rc 136 (SIGFPE) and prints nothing; output still in the stdout buffer is lost.

## Cause

`src/codegen/exprs/inline-fns.yo`: `_arith_checked_expr` and `_div_checked_expr` list the fixed-width types,
`isize` and `usize`, and end in "Non-integer (float): plain op", which the C integer types fall into. The
emitted C is compiled with `-fwrapv`, so the signed sum is defined and wraps.
`_neg_checked_expr` has the same list and the same fall-through (`-int(MIN)` is `int(MIN)`).

## Fix

Give the C integer types a width and a signedness in one place (`long` and `ulong` are 32 bits on Windows
and on wasm32; `char` is unsigned on Linux arm64, where no `-fsigned-char` is passed) and let the guards read it. The YIR builder has that table (`_int_of` in
`src/evaluator/yir-build/builtins.yo`) and lowers the checks for these types, so the C printed from the YIR
form will abort where the emitter's C does not.
