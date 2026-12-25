# A `comptime(...)` parameter of a `c_include` function accepts a run-time argument

**Severity:** S3 — the program is wrong and is refused, but by an error about generated C instead of a Yo diagnostic at the call.

- Filed: 2026-12-24 by the E0638 lane (VERDICTS-121 Q4).
- Status: open. Reproduced on `yo 0.2.92` (a stage 1 of develop near `da69739ee6`).

## Reproducer

```yo
pragma(Pragma.AllowUnsafe);
{ println } :: import("std/fmt");
sse :: c_include(
  "<emmintrin.h>",
  __m128i : Type,
  _mm_set1_epi32 : (fn(a : int) -> __m128i),
  _mm_shuffle_epi32 : (fn(a : __m128i, comptime(n) : i32) -> __m128i),
  _mm_cvtsi128_si32 : (fn(a : __m128i) -> int)
);
main :: (fn() -> unit)({
  (k : i32) = i32(0);
  v := unsafe(sse._mm_set1_epi32(int(8)));
  w := unsafe(sse._mm_shuffle_epi32(v, k));
  r := unsafe(sse._mm_cvtsi128_si32(w));
  println(&r);
});
export(main);
```

`yo check` passes. `yo compile` fails in the C compiler:

```text
imm3.out.c:2331:54: error: argument to '__builtin_ia32_pshufd' must be a constant integer
```

A Yo function with a `comptime(n)` parameter refuses `k` at the call.

## Root cause

The per-parameter `comptime` flags are kept in a table keyed by function id (`g_func_param_comptime`, `src/evaluator/types/function.yo`) and are checked for a callee that is a function value. A `c_include` member is an unknown value of a function type, so the call never looks its flags up.

## Fix direction

At a call of an extern function, read the flags of its declaration (`FfiDecl.comptime_params`, `src/evaluator/exprs/c-include.yo`, holds them for a `c_include`) and require a compile-time argument, with the same error as a Yo callee's.

## Test

Lands with the fix: a cli-case beside `compile-a-c-include-declaration-that-disagrees-with-its-header-is-e0638`.
