# A floating-point result depends on the C compiler's contraction

**Severity:** S2 (one program prints different numbers on arm64 and x86-64)
**Found:** 2026-12-25, reading the C of a float expression beside the one-temporary-per-step form the YIR printer will emit
**Fixed:** 2026-12-25, v0.2.94. Tests: `tests/float-rounding.test.yo`, `tests/cli-cases/a-float-result-does-not-depend-on-fma`.

## Reproducer

```yo
{ println } :: import("std/fmt");
main :: (fn() -> unit)({
  a := runtime(f64(0.1));
  b := runtime(f64(10.0));
  c := runtime(f64(-1.0));
  product := (a * b);
  steps := (product + c);
  one := ((a * b) + c);
  println(`steps ${steps} one expression ${one}`);
});
export(main);
```

On an arm64 Mac, and on x86-64 with `--cflags=-mfma`:

```
steps 0 one expression 5.55112e-17
```

On x86-64 without the flag both are 0, and so is the same expression at compile time.

## Cause

Yo emits `((a * b) + c)` as one C expression. clang's default is `-ffp-contract=on`: inside one expression it may fuse a
product and a sum into one instruction that rounds once, where the target has it. arm64 always does; x86-64 only with
`-mfma` or an `-march` that has it. So the number depended on the target, on `--cflags`, on the C compiler (gcc under
`-std=c11` does not fuse, clang and zig do, at `-O0` too), and on where codegen puts a temporary. A printer that gives
each step a temporary would have changed the results of existing programs silently.

## Fix

A float operator rounds once per operation on every target, as in Rust, and a fused result comes only from `mul_add`. The
driver passes `-ffp-contract=off` beside `-fwrapv` (`src/cli.yo`); the compile, link and per-chunk command lines and the
`yo test` batches all take that list. The workflows and scripts that compile Yo-emitted C by hand pass it too. The flag
stands before `--cflags`, so `--cflags=-ffp-contract=fast` or `-ffast-math` still opts a program out. It also reaches the C files a
program links, as `-fwrapv` does.

## Checked beside it

- Compile time and run time agree: a compile-time operation is computed as an `f64` and rounded to its type, once per
  operation, which gives the correctly rounded `f32` for `+`, `-`, `*` and `/`.
- Excess precision does not reach a supported target: `FLT_EVAL_METHOD` is 0 under clang for x86-64, i686, arm64 and
  wasm32. gcc for i686 is different (`issues/2026-12-25-gcc-for-i686-keeps-x87-excess-precision.md`).
- `%` on two compile-time floats does not fold (`issues/2026-12-25-float-remainder-is-not-evaluated-at-compile-time.md`).
