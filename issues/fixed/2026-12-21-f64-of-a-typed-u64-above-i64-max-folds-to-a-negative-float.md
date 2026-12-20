# `f64(u64(18446744073709551615))` folds to `-1.0` at compile time, and `comptime_int(u64.MAX)` to `-1`

**Severity:** S2 — a silently wrong compile-time value: a constant conversion of a typed `u64` above `i64.MAX` to a float or to `comptime_int` reads the value's negative `i64` pattern; the same conversion at run time is right.

- Filed: 2026-12-21 (lane `v91-fix-comptime-wrap`, the reader audit of [`VERDICTS-124`](../../plans/verdicts/VERDICTS-124-comptime-int-true-sign.md)).
- Status: fixed 2026-12-21 on `v0291/fix-comptime-wrap` (v0.2.91).

## Reproducer

```yo
test("t01", {
  comptime_assert(f64(u64(18446744073709551615)) > f64(0.0), "f64 of the typed u64.MAX is positive");
});
```

`yo test` on the stage 1 of `872b3ee924` (`v0291/fix-comptime-wrap`, the first E0952 step):

```
error: f64 of the typed u64.MAX is positive
  --> tmp/rows/t01.test.yo:2:3
```

and `comptime_assert(comptime_int(u64(18446744073709551615)) > 0)` fails the same way (`error[E1101]: Assertion failed for "comptime_assert"`).

## Root cause

`try_to_convert_to_numeric_type` (`src/evaluator/calls/numeric-type.yo`, Case 1) copied a compile-time `IntLit` text into the target unchanged. A typed `u64` carries the `i64` pattern text (`u64.MAX` is `"-1"`), so the float target got `FloatLit("-1")` and the `comptime_int` target the `comptime_int` -1.

## Fix

The crossing re-encodes (VERDICTS-124 §4.4, extended to float targets): from a typed 64-bit unsigned source, a float or `comptime_int` target takes the value's unsigned text (`u64(n).to_string()`); every other source keeps its text. Rows in `tests/comptime-overflow.test.yo`, test "a comptime_int folds exactly on its true value inside the window": `f64(u64(18446744073709551615)) > f64(0.0)` and `comptime_int(u64(18446744073709551615)) > 0`, both failing before.
