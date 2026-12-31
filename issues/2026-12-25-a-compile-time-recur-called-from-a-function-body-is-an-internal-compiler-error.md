# A compile-time function that calls itself with `recur` is an internal compiler error when a function body calls it

**Severity:** S2 — a right program passes `yo check` and `yo compile` stops with E1301.

- Filed: 2026-12-25 by the lane of E0958. Status: open. Reproduced with a stage 1 of develop `29e52ed805` and three branches since merged (Linux), and on the head of that lane (macOS).

## Reproducer

```yo
{ println } :: import("std/fmt");
fact :: (fn(comptime(n) : i32) -> comptime(i32))(if(n <= i32(1), i32(1), n * recur(n - i32(1))));
main :: (fn() -> unit)({
  x :: fact(i32(5));
  println(x);
});
export(main);
```

```text
error[E1301]: internal compiler error: Failed to transpile part of main's body — the emitted C for "__yo_user_main" contains an untranspiled expression, so the program would run without it
```

Both of these print `120`: the same function with `fact(n - i32(1))` for the `recur`, and the same `recur` with `X :: fact(i32(5));` at the top level of the module.

## Root cause

`evaluate_recur` (`src/evaluator/exprs/recur.yo`) answers `recur(...)` with an unknown value while a function body is validated (`is_validating_function_definition`), and a compile-time function that the body calls runs under that flag. The call by name has no such short cut. That the unknown value is what codegen cannot print was not traced.

## Fix direction

Let a compile-time function that runs with known arguments take the path of its own name, as a type constructor does for a call of its own type. A recursion with no end then hangs as it does by name (`issues/fixed/2026-12-02-unbounded-compile-time-function-recursion-hangs-yo-check.md`).

## Test

A run of the reproducer in `tests/comptime.test.yo`.
