# An assignment to a field of a module-level binding, written at the top level, never runs

**Severity:** S2 — the program runs with the old value and no diagnostic.

**Status: FIXED** in v0.2.94 (#2723): the statement is E0410
(`tests/cli-cases/a-top-level-statement-nothing-runs-is-e0410`).

**Found:** 2026-12-24, by lane `v0294/ir-roots` (develop `b8d6b1d679`, x86_64 Linux).

## Reproducer

```yo
{ println } :: import("std/fmt");
P :: struct(a : i32, b : i32);
_one :: (fn() -> i32)(i32(1));
(mut(p) : P) = P(a : _one(), b : i32(2));
p.a = i32(9);
main :: (fn() -> unit)({
  println(&i32(p.a));
});
export(main);
```

`yo check` accepts it and the program prints `1`. `p = P(a : i32(9), b : i32(2));` in the same place runs.
A `while` and an `if` at the top level are lost the same way.

## Root cause

The module walk (`_evaluate_anonymous_module_begin_exprs_inner`,
`src/evaluator/values/anonymous-module.yo`) records an `=` for the module's initialization only when its left
side is `(x : T)` or the bare name of a recorded global. It evaluates every other statement and drops it. A
call written as a statement at the top level is lost at the same place
(filed separately, 2026-12-23).

## Fix

One rule for all of them: a top-level statement that is not evaluated at compile time is either recorded for
the initialization or refused with a diagnostic.

## Test

A `tests/cli-cases/` program for each shape (field assignment, `if`, `while`), expecting the diagnostic or
the value.
