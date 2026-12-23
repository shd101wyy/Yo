# A compile-time `f32` is not rounded to `f32`: `f32(16777217)` is 16777217 at compile time and 16777216 at run time

**Severity:** S1 — a compile-time comparison gives a different answer than the same comparison at run time, silently: `comptime_assert(!(f32(16777217) == f32(16777216.0)))` passes, and the program it is in prints `true` for that `==`.

- Filed: 2026-12-21 (lane `v92-comptime-int`, the probe [`VERDICTS-126`](../../plans/verdicts/VERDICTS-126-comptime-int-unbounded.md) §5 asked for: `f32(1152921573326323713)` at compile time and at run time). An old defect of the 64-bit domain; VERDICTS-126 does not change it.
- Status: fixed 2026-12-23 on `v0293/comptime-slots`.

## Fix

A value that becomes an `f32` is rounded where it does: the cast, an operation's result, a literal typed by its context, and every slot (`adopt_comptime_slot_type`, `comptime_value_at_type`). An integer and a float literal are rounded once from their decimal digits (`float_digits_at_type`, `src/evaluator/utils.yo`, on C's `strtof`; no `BigNat` arithmetic is needed); a `comptime_float` constant is held as an `f64` and rounds like one (`float_raw_at_type`). The same rule fixes a float pattern on an `f32` scrutinee, `match(x, 0.1 => …)`, which compared the `f32` with the C double `0.1` and never matched.

Tests: `tests/comptime-slots.test.yo`.

## Symptom

On a stage 1 of `885d1d2e35` (develop `1b9722312b` plus K1), the reproducer [`issues/repros/2026-12-21-a-compile-time-f32-is-not-rounded-to-f32.yo`](../repros/2026-12-21-a-compile-time-f32-is-not-rounded-to-f32.yo) compiles (its `comptime_assert(!(C == f32(16777216.0)))` holds) and prints:

```text
same as 2^24 at run time: true
```

`16777217` (2^24 + 1) has no `f32`; C rounds it to `16777216`. At compile time `f64(f32(16777217)) == f64(16777216.0)` is false, and `f64(f32(1152921573326323713)) == f64(1152921573326323712.0)` is true: the value is the `f64` rounding, not the `f32` one (`1152921642045800448`).

## Root cause

A compile-time float is a `FloatLit` text read and written through `f64` (`parse_raw_float`, `f64_raw_roundtrip`, `src/evaluator/utils.yo`), and nothing narrows it when its type is `f32`: `make_float_val` (`src/evaluator/builtins/comptime-numeric-fns.yo`) renders the `f64` result for every float type, and the `T(x)` cast (`src/evaluator/calls/numeric-type.yo`) keeps the source text for a float target. Codegen then writes the text with an `f` suffix and C rounds it once, so the run time holds the `f32` value the compile time never computed.

## Fix shape

Round to `f32` wherever a compile-time value takes the type `f32`: the cast, `make_float_val` at `f32`, and a slot coercion into `f32`. Rounding an `f64` to `f32` can round twice (an integer read as `f64` first, then narrowed: `1152921573326323713` gives `1152921504606846976` that way, not C's `1152921642045800448`), so a `comptime_int` source is rounded to `f32` from its exact value (`BigNat`, VERDICTS-126) and a decimal float literal from its text.

## Test

Rows in `tests/comptime-overflow.test.yo` (or a float test file), each failing before the fix: `comptime_assert(f32(16777217) == f32(16777216.0))`, `comptime_assert(f64(f32(1152921573326323713)) == f64(1152921642045800448.0))`, and the reproducer's run-time line compared with its compile-time one.
