# `i8` and `i16` `MIN / -1` does not abort

**Severity:** S1 — `i8(-128) / i8(-1)` is `-128` and `i16(-32768) % i16(-1)` is `0`, silently, where the
manual promises the abort.

**Found by:** the fix for
`issues/fixed/2026-12-24-arithmetic-on-the-c-integer-types-is-not-checked.md` (lane v94-c-int-arith,
2026-12-24), reading the division guard.

## Reproducer

```yo
{ println } :: import("std/fmt");
main :: (fn() -> unit)({
  a := i8(-128);
  b := i8(-1);
  println(`i8 ${a / b}`);
  c := i16(-32768);
  d := i16(-1);
  println(`i16 ${c % d}`);
});
export(main);
```

## Observed

`yo` 0.2.92 and develop, Linux x86-64, rc 0:

```text
i8 -128
i16 0
```

## Cause

`_div_checked_expr` passed the 32-bit MIN to `__yo_div_guard` for `i8`, `i16` and `i32` alike, so the
MIN / -1 test never matched below 32 bits.

## Fix

The guard takes each type's own MIN from `integer_layout`. `tests/c-int-arithmetic-abort.test.yo`.
