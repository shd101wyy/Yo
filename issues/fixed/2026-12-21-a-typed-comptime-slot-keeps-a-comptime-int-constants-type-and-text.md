# A typed `comptime(...)` slot keeps a `comptime_int` constant's type and text: `(comptime(f) : f64) = 3` is still a `comptime_int`, and one `u64` value has two instances

**Severity:** S2 — valid programs are rejected (E0605), and one function is specialized twice for one value. No wrong value was found.

- Filed: 2026-12-21 (lane `v92-comptime-int`, the probes [`VERDICTS-126`](../../plans/verdicts/VERDICTS-126-comptime-int-unbounded.md) §3 Q4 and §4 A6 asked for). Not fixed there: VERDICTS-126 keeps it out of that lane.
- Status: fixed 2026-12-23 on `v0293/comptime-slots`.

## Fix

The slot rule of [the array constants' fix](2026-12-22-an-array-constant-of-untyped-integers-keeps-its-i32-elements-in-a-typed-array-slot.md) covers a number too: a constant evaluated for a typed slot takes the slot's type and the text that type holds (`adopt_comptime_slot_type`), and a `comptime(n) : u64` parameter binds at `u64`.

Tests: `tests/comptime-slots.test.yo`.

## Symptom

Every probe ran on a stage 1 of `v0292/comptime-int`'s base `885d1d2e35` (develop `1b9722312b` plus K1). The reproducer is [`issues/repros/2026-12-21-a-typed-comptime-slot-keeps-a-comptime-int-constants-type-and-text.yo`](../repros/2026-12-21-a-typed-comptime-slot-keeps-a-comptime-int-constants-type-and-text.yo).

1. **A `comptime` binding typed `f64` keeps `comptime_int`.** `(comptime(f) : f64) = 3; g :: (f * f64(2.0));`:

   ```text
   error[E0605]: Type mismatch for parameter "rhs":
   - Expected: comptime_int
   - Got     : f64
     --> …:9:13
   9 |   g :: (f * f64(2.0));
   ```

2. **A `::` constant passed to a `comptime(n) : u64` parameter binds `n` as `comptime_int`.** With `X :: 5;` and `last_digit :: (fn(comptime(n) : u64, …) -> (r : u64))(n % u64(10))`, `last_digit(X)` is the same E0605 at `n % u64(10)`, while `last_digit(5)` and `last_digit(u64(5))` check. A `(comptime(c) : u64) = X;` binding passed on behaves the same.

3. **One `u64` value has two instances.** `pick :: (fn(comptime(n) : u64, k : i32, …) -> (r : i32))(k)` called with `(comptime(c) : u64) = X` (`X :: 18446744073709551615`) and with `(comptime(d) : u64) = u64(18446744073709551615)` emits two C functions, `yo_id_…_18446744073709551615_rtparam0_comptime_int_…` and `yo_id_…__1_rtparam0_u64_…`. This is VERDICTS-124's "two spellings of one `u64` value" ("The other side"): the slot holds the unsigned text when it was filled from an untyped constant and the `i64` pattern text (`-1`) when it was filled from a cast. VERDICTS-126 §3 Q4 corrects VERDICTS-124: both spellings are inside 64 bits, so `BigNat` does not unify them.

A type built from the two spellings is one type (`Tag(X)` and `Tag(u64(18446744073709551615))` emit one struct, and a value of one is assigned to the other), and a typed `==` reads both spellings as the same bits.

## Root cause

A slot coercion of a compile-time number returns only a TYPE and leaves the value as it is: `comptime_numeric_slot_type` (`src/evaluator/values/integer.yo`) checks the fit and hands back the slot type, and the `IntLit` keeps the `comptime_int` text. The `comptime` parameter path does not even take the slot type: `try_to_call_function_with_arguments`'s lowering (`src/evaluator/calls/helper.yo`, `lowered := cond((param_is_ct || pt_is_comptime) => Rc.clone(arg_ty), …)`) binds a `comptime` parameter at the ARGUMENT's type, so `n` is a `comptime_int` and the specialization is keyed by the `comptime_int` text. The typed `comptime` binding (symptom 1) keeps the right-hand side's type the same way.

## Fix shape

VERDICTS-126 §3 Q4: the slot coercion re-encodes the value into the slot type's convention, as the `T(x)` cast does (`src/evaluator/calls/numeric-type.yo`), through one helper beside `comptime_numeric_slot_type`: the `i64` pattern text and the slot's type for an integer slot, a `FloatLit` for a float slot. The `comptime` parameter and the `comptime` binding call it. This also gives a float slot a `FloatLit`, so codegen no longer receives an `IntLit` at a float type.

## Test

Rows in `tests/comptime-overflow.test.yo`, each failing before the fix: the reproducer's three lines as `comptime_assert`s (`g == f64(6.0)`, `last_digit(X) == u64(5)`), and `last_digit(c) == u64(5)` for `(comptime(c) : u64) = 18446744073709551615`. For symptom 3, a cli-case that emits C for `pick(c, …)` and `pick(d, …)` and finds one specialization.
