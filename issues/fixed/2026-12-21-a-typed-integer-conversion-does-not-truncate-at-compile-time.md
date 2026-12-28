# A conversion between typed integers does not truncate at compile time: `u8(i32(300)) == u8(44)` is false in `comptime_assert`, true at run time

**Severity:** S2 — a silently wrong compile-time value: the manual says a conversion between typed integers truncates (`docs/en-US/SYNTAX.md`: `g := u8(i32(300)); // … (g == 44)`), the run time does, and the compile-time fold keeps the untruncated value.

- Filed: 2026-12-21 (lane `v91-fix-comptime-wrap`; [`VERDICTS-124`](../../plans/verdicts/VERDICTS-124-comptime-int-true-sign.md) §9 asked for it to be filed if it reproduced; out of that lane's scope).
- Status: fixed (v0.2.96).

## Reproducer

```yo
test("t02", {
  comptime_assert(u8(i32(300)) == u8(44), "a typed conversion truncates at compile time");
});
```

`yo test` on the stage 1 of `872b3ee924` (`v0291/fix-comptime-wrap`):

```
error: a typed conversion truncates at compile time
  --> tmp/rows/t02.test.yo:2:3
```

The run-time form passes on the same binary (`g := u8(i32(300)); assert(g == u8(44), …)`): C's conversion of the emitted `300` truncates.

## Root cause

`try_to_convert_to_numeric_type` (`src/evaluator/calls/numeric-type.yo`, Case 1): a TYPED integer source is not range-checked (only a `comptime_int` source is, through `check_comptime_int_value_fits`), and its text goes to the target with no wrap to the target's width. After VERDICTS-124 the text is re-encoded to the `i64` pattern (`parse_raw_int(raw).to_string()`), which is the identity for `300`. So `u8(i32(300))` holds `IntLit("300")` typed `u8`, and every compile-time reader compares 300.

## Expected

The compile-time value is the run-time one: the source's pattern wrapped to the target's width, as `apply_bounds` (`src/evaluator/builtins/comptime-numeric-fns.yo`) wraps a shifted value: `u8(i32(300))` is 44, `i8(u8(200))` is -56, `u32(i64(-1))` is 4294967295.

## Test

`tests/comptime-overflow.test.yo` (or `tests/comptime.test.yo`): `comptime_assert(u8(i32(300)) == u8(44))`, `comptime_assert(i8(u8(200)) == i8(-56))`, failing before the fix.

## Fix (2026-12-28)

The conversion of a typed integer wraps to the target's width at compile time (`apply_bounds`), as the run-time cast
does (`try_to_convert_to_numeric_type`, `src/evaluator/calls/numeric-type.yo`). A `comptime_int` source is still
range-checked (E1102).

Test: `tests/comptime-overflow.test.yo`, "a typed integer conversion truncates at compile time".
