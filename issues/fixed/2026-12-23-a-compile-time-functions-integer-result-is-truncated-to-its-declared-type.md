# A compile-time function's integer result is truncated to its declared type: `comptime(u8)` returns 44 for 300

**Severity:** S1 — a program that type-checks holds a wrong number, with no Yo diagnostic.

- Filed: 2026-12-23 (lane `v93-comptime-slots`, a probe of the slots a compile-time integer can reach). An old defect.
- Status: fixed 2026-12-23 on `v0293/comptime-slots`.

## Symptom

```yo
{ println } :: import("std/fmt");
f :: (fn(comptime(n) : comptime_int) -> comptime(u8))(n);
main :: (fn() -> unit)({
  r := f(300);
  println(`${r}`);
});
export(main);
```

Compiled with develop's stage 1 `typed-literal-refs` of 2026-12-23 it printed `44`. The same happened when the result was a local (`m :: (n + 1); m`), a `cond` arm, a `return(n)` and an array (`comptime(Array(u8, 2))` with the body `[n, n]`).

## Root cause

The definition check compares a body's value with the result type only when the value is known at definition time, and here it is a parameter. The execution of the call (`src/evaluator/calls/comptime-fn.yo`) took the body's value as it was, a `comptime_int` 300, and gave it the declared type. The body was also evaluated with the CALL's expected type instead of the result's.

## Fix

The body is evaluated for the declared result type, and its value is held at that type (`comptime_value_at_type`): an integer that does not fit is E1102.

Tests: `tests/comptime-slots.test.yo`, "a compile-time function's result is held at its declared type".
