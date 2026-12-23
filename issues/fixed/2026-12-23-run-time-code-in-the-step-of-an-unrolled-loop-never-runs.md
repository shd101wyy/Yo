# Run-time code in the step of an unrolled loop never runs

**Severity:** S1 — a wrong program with no diagnostic: the step is type-checked, and its code is left out.

- Filed 2026-12-23 by the `control` lane of the lowered form, from reading `evaluate_while`, then run.
- Status: fixed on `v0294/unrolled-step`, test `tests/unrolled-loop-exits.test.yo`. Seen with a develop stage 1 of
  2026-12-23.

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

A loop with an empty body (`while(comptime(c), { …; println("s"); }, {})`) lost its step the same way: only the body was
asked whether it has code that runs, so the loop was evaluated in place and nothing was emitted.

## Fix

The evaluated step of each iteration is recorded beside its body (`comptime_unrolled_steps`), and codegen emits it after
the body's copy, where a `continue` of that copy goes. The step gets its own block frame, as a run-time loop's does, so
its temporaries are dropped once per iteration. A step with code that runs makes the loop one to unroll.
