# A folded constant expression does not enter a `usize` or `isize` slot

**Severity:** S2 — valid code is rejected with a misleading type error; the workaround is a cast, `usize(8 * 1024)`.

**Status:** Fixed 2026-12-22 (branch `v0292/comptime-bitwise`). Present in v0.2.90.

## Reproducer

```yo ignore
(bytes : usize) = (8 * 1024);
buf :: Array(u8, 8 * 1024);
f :: (fn() -> usize)(8 * 1024);
```

Each line, alone in a file, fails `yo check`:

```
error[E0601]: Cannot unify incompatible types: "comptime_int" and "usize"
```

A bare literal (`(bytes : usize) = 8192`) and every fixed-width slot (`(b : u8) = (200 + 5)`) are accepted, as `docs/en-US/SYNTAX.md` ("Integer literals and compile-time integers") says.

## Root cause

The operator call is typed against the slot, and `_synthesize_types_impl`'s fallback (`src/evaluator/types/synthesizer.yo`) lets a compile-time numeric meet a run-time one. Its test, `_is_runtime_numeric`, listed `Int` and `Float`; `usize` and `isize` are their own variants (`TypeValueNode.Usize`, `.Isize`) and were missing.

## Fix

The two variants are in `_is_runtime_numeric`. The slot's range check (E1102) is the one every integer slot runs.

## Test

`tests/comptime-overflow.test.yo`, "a folded constant enters a usize and an isize slot".
