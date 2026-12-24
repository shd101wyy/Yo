# Run-time code in the step of an unrolled loop never runs

**Severity:** S1 — a program that type-checks silently leaves out statements it was told to run.

- Filed 2026-12-23 by the `control` lane of the lowered form, from reading `evaluate_while`, then run.
- Status: open. Seen with a develop stage 1 of 2026-12-23.

## Reproducer

```yo
{ println } :: import("std/fmt");
main :: (fn() -> unit)({
  mut(i) :: i32(0);
  while(
    comptime(i < i32(3)),
    {
      i = (i + i32(1));
      println("step");
    },
    {
      println("body");
    }
  );
});
export(main);
```

It prints `body` three times and `step` never. Expected: `body`, `step`, three times over.

## Cause

`evaluate_while` (`src/evaluator/exprs/while.yo`) unrolls a loop whose condition is known at compile time and whose
body is not. It clones and evaluates the body and the step for each iteration, and records the body's copies on
`comptime_unrolled_bodies`. The step's copies (`cloned_step`) are evaluated for their environment and then dropped, so
`generate_while_loop` (`src/codegen/exprs/while-loop.yo`), which prints the recorded bodies in sequence, has nothing to
print for them.

The lowered form has the same gap: `_lower_unrolled` (`src/evaluator/yir-build/control.yo`) reads the same record.

## Fix

Record the evaluated step of each iteration beside its body, and let both readers place it after the body's copy, where
a `continue` of that copy goes.
