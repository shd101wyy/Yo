# `%` on two compile-time floats is not evaluated at compile time

**Severity:** S3 (a valid constant expression is refused; `+`, `-`, `*` and `/` fold)
**Found:** 2026-12-25, comparing compile-time float results with run-time ones

## Reproducer

```yo
A :: (f64(5.5) % f64(2.0));
main :: (fn() -> unit)({
  (x : f64) = A;
});
export(main);
```

```
error: Expected compile-time value for "A".
Got runtime value. Please consider using ":=" instead of "::":
f64(5.5) % f64(2.0)
```

`A :: (5.5 % 2.0);` gives the same error. At run time `%` on floats is C's `fmod`.

## Cause

`std/prelude.yo` implements `ComptimeRem` for `comptime_int` and the integer types only. `f32`, `f64` and `comptime_float`
have `ComptimeDiv` and the run-time `Rem`, so the operator resolves to the run-time one and its result is no compile-time
value. The fix needs a builtin beside `__yo_comptime_f64_div` that takes C's `fmod`, and the three implementations.
