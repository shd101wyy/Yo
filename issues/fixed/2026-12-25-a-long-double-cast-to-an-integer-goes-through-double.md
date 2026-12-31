# A cast from `longdouble` to an integer goes through `double` and loses digits

**Severity:** S1 — `i64(x)` and `u64(x)` of a `longdouble` that holds a whole number above 2^53 give another number,
and every integer cast of a `longdouble` just below a whole number can round up, with no diagnostic, on every target
whose `long double` is wider than `double`.

**Status:** fixed.

**Found by:** lane `ll-body` of the LLVM backend (2026-12-25), comparing the comment of `CastKind.FloatToInt`
(`src/yir/body.yo`: "rounds toward zero and saturates") with the C emitter.

## Reproducer

```yo
{ println } :: import("std/fmt");
main :: (fn() -> unit)({
  x := longdouble(runtime(i64(9007199254740993)));
  println(`${i64(x)}`);
  mut(step) := longdouble(1.0);
  mut(i) := i32(0);
  while(i < i32(60), {
    step = (step / longdouble(2.0));
    i = (i + i32(1));
  });
  println(`${i32(longdouble(1.0) - step)}`);
});
export(main);
```

## Observed

Linux x86-64, where `long double` is x87's 80 bits and holds every `i64`:

```text
9007199254740992
1
```

Expected `9007199254740993`, and `0` for `1 - 2^-60`, which is below 1 and is rounded toward zero.

## Cause

The emitter wrote the saturating cast as `__yo_sat_i64((double)(x), …)` for every floating source
(`_as_saturating_expr`, `src/codegen/exprs/inline-fns.yo`). The cast to `double` is exact for an `f32` and an `f64`,
and rounds a `long double` to 53 bits, to the nearest, before the conversion and before the range check.

By format of `long double`:

| Target | Precision | Wrong before |
| --- | --- | --- |
| Linux, macOS, FreeBSD and MinGW x86-64 (x87) | 64 bits | yes |
| Linux arm64, wasm32 (binary128) | 113 bits | yes |
| macOS arm64, Windows (MSVC) | 53 bits | no: it is a `double` |

## The rest of the family

Read and measured with the same test: an integer to a `longdouble`, a `longdouble` to an `f64` and to an `f32`, and an
`f32` or `f64` to a `longdouble` are one plain C cast each, and round once. Yo has no 128-bit integers. A compile-time
integer above 2^53 reaches the `longdouble` with all its digits, because it is written as a C integer constant. The
LLVM printer converts a `long double` directly and was right.

## Fix

A `long double` pair of the two helpers, `__yo_sat_i64l` and `__yo_sat_u64l`, chosen when the source is a `longdouble`:
the NaN test, the range checks and the conversion all stay in the source's format.

Test: `tests/longdouble-cast.test.yo`.
