# A lowered body negates an unsigned `char` without its check

**Severity:** S1 — a silently wrong value where the program has to abort, on Linux arm64 and FreeBSD arm64. Only in bodies printed from YIR: `YO_EMIT_VIA=auto` or `yir`, and the LLVM backend. The default emitter is right.

**Found:** 2026-12-30, by the first run of `native.yml` with `emit_via=yir` (`tests/c-int-arithmetic-abort.test.yo`, "char aborts on overflow and a zero divisor", Linux arm64). **Status:** fixed (v0.2.98).

## Reproducer

With `YO_EMIT_VIA=yir` and `--target aarch64-unknown-linux-gnu`:

```yo
{ println } :: import("std/fmt");
main :: (fn() -> unit)({
  x := char(1);
  y := unsafe(__yo_op_neg(x));
  _ := y;
  println("returned");
});
export(main);
```

It prints `returned`. The tree emitter's program ends with `integer negation overflow`.

## Root cause

`-x` of an unsigned type wraps in Yo and has no check, of a signed one it has. C leaves the sign of `char` to the target, so Yo checks the negation of a `char` everywhere: `-x` must be a `char`. The lowering (`_guard`, `src/evaluator/yir-build/builtins.yo`) asked only whether the type is signed, and on Linux arm64 `char` is not.

The file had a table of its own for the width and the sign of every integer type. For `char` it named Linux and left out FreeBSD.

## Fix

The check is made for a signed type and for `char`. The table is gone: the lowering asks `integer_layout` (`src/types/utils.yo`), which answers for the target and which the tree emitter and the printer of lowered bodies ask too.

Every other question about a size, an alignment or a sign in `src/evaluator/yir-build/`, `src/yir/` and `src/codegen/yir/` was read on 2026-12-30. It goes to `integer_layout`, to the target, or to the C compiler as `sizeof`, `_Alignof` and `offsetof`. The alignment that orders the fields of a frame decides only their order.

The test that found it is its regression test. It fails before the fix only where `char` is unsigned, so on Linux arm64 under `yir`.
