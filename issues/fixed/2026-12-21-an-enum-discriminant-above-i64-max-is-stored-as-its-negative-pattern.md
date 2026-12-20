# An enum discriminant above `i64.MAX` is accepted and stored as its negative `i64` pattern: `i64(E.A)` reads `-8446744073709551616` for `A = 10000000000000000000`

**Severity:** S3 — a silently wrong compile-time value, on a discriminant no program in the tree writes: the declared value is read back as a different number with no diagnostic.

- Filed: 2026-12-21 (lane `v91-fix-comptime-wrap`, the reader audit of [`VERDICTS-124`](../../plans/verdicts/VERDICTS-124-comptime-int-true-sign.md)).
- Status: fixed 2026-12-21 on `v0291/fix-comptime-wrap` (v0.2.91).

## Reproducer

`tmp/rows/e01.test.yo` in the lane's worktree:

```yo
Big :: enum(A = 10000000000000000000, B = 1);
test("e01", {
  comptime_assert(u64(Big.A) == u64(10000000000000000000));
  comptime_assert(i64(Big.A) != i64(-8446744073709551616), "i64 of a discriminant above i64.MAX is not its pattern");
});
```

`yo test tmp/rows/e01.test.yo --parallel 1` on the stage 1 of `872b3ee924` (`v0291/fix-comptime-wrap`, the first E0952 step):

```
error: i64 of a discriminant above i64.MAX is not its pattern
```

The declaration is accepted, and the second assertion fails: `i64(Big.A)` is `-8446744073709551616`.

## Root cause

`_evaluate_discriminant` (`src/evaluator/types/enum.yo`) reads the discriminant's `IntLit` text with `parse_raw_int`, which returns the 64-bit pattern, and keeps it as the variant's `i64` discriminant (`variant_discriminants : ArrayList(i64)`; C emits it as the enum constant). Nothing checked that a `comptime_int` discriminant fits `i64`, so a value above `i64.MAX` became its negative pattern.

## Fix

A `comptime_int` discriminant is checked against `i64` with `check_comptime_int_value_fits` before it is parsed: `A = 10000000000000000000` is E1102 "the compile-time value 10000000000000000000 does not fit in i64". Since VERDICTS-124 the text is the true value, so the check is exact. No discriminant in `std/`, `src/`, `tests/` or `docs/` is above `i64.MAX` (`grep` for a 16-digit hex or 19-digit decimal discriminant: no hit).

## Test

`tests/comptime-overflow.test.yo`, test "a typed slot checks the true sign of a comptime_int": `comptime_expect_error(BigDisc :: enum(A = 10000000000000000000, B = 1), "does not fit in i64")`. Before the fix the declaration raised no error.
