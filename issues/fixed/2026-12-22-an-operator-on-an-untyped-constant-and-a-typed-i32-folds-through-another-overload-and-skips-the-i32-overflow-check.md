# An operator on an untyped constant and a typed `i32` folds through another overload and skips the `i32` overflow check

**Severity:** S1 — `2147483647 + i32(1)` is accepted as an `i32` that holds 2147483648: a wrong value with no diagnostic.

**Status:** Fixed 2026-12-22 (branch `v0292/comptime-bitwise`). Present in v0.2.90, v0.2.91 and `v0292/comptime-int` `2551421864`.

## Reproducer

```yo ignore
a :: (2147483647 + i32(1));
(b : i32) = a; // accepted; the same sum written i32(2147483647) + 1 is E1102
m :: (2147483647 * i32(4));
(c : i32) = m; // accepted
```

`yo check` exits 0. Expected, as for two typed operands: `error[E1102]: Integer overflow in compile-time evaluation`.

## Root cause

An infix operator picks its overload twice (`_evaluate_function_call_unanchored`, `src/evaluator/calls/function.yo`). A `comptime_int` receiver's candidates are its own methods and `i32`'s. The first pick takes the overload whose right operand accepts the argument, `i32`'s `Add(i32)`, and gives the call its type. The second pick, which only wants a compile-time overload to fold through, took the FIRST candidate with a compile-time result, whatever its operand types: `comptime_int`'s `ComptimeAdd(comptime_int)`. The unbounded fold then produced the value and `i32` the type, so no `i32` range check ran.

It surfaced here because the new `comptime_int` shift and bitwise impls put the six remaining operators on the same path: `1 << i32(40)` was refused by `i32`'s fold and became an `i32` holding 2^40.

## Fix

The second pick is `_comptime_operator_twin`: the selected overload itself when its result is compile-time, else the compile-time overload over the same operand types (`ComptimeAdd(i32)` beside `Add(i32)`). With no such twin the call stays a run-time one.

## Test

`tests/comptime-overflow.test.yo`, "an untyped constant and a typed i32 fold through i32's own overload" and "an untyped shift or mask operand meets a typed one at the typed one's type".
