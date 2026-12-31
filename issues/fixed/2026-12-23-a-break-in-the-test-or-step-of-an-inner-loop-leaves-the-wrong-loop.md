# A `break` in the test or step of an inner loop leaves the wrong loop

**Severity:** S1 — the evaluator checks the exit against one loop and the program leaves another.

- Filed 2026-12-23 by the `control` lane of the lowered form.
- Status: fixed on `v0294/unrolled-step`, test `tests/unrolled-loop-exits.test.yo`. Seen with a develop stage 1 of
  2026-12-23.

## Reproducer

```yo
{ println } :: import("std/fmt");
main :: (fn() -> unit)({
  (mut(n) : i32) = i32(0);
  while(n < i32(2), {
    n = (n + i32(1));
    (mut(k) : i32) = i32(0);
    while({
      if(k == i32(1), {
        break;
      });
      k < i32(3)
    }, k = (k + i32(1)), {
      println(`n ${n} k ${k}`);
    });
    println("after inner");
  });
});
export(main);
```

It prints `n 1 k 0`, `after inner`, `n 2 k 0`, `after inner`: the `break` left the inner loop. A `break` in the step
does the same.

## Cause

`evaluate_while` (`src/evaluator/exprs/while.yo`) sets `is_evaluating_loop_body` for the body alone, so a `break` in the
test or the step belongs to the loop around. With no loop around, the same `break` is refused:
`The "break" keyword can only be used inside a loop.` Codegen (`src/codegen/exprs/while-loop.yo`) sets the inner loop's
label before it prints the test and the step. So the values the exit drops, and the state of each variable after the
loops, are judged for the outer loop while the C leaves the inner one.

## Fix

The exit is the enclosing loop's, as the evaluator has it. Codegen prints the test and the step with the enclosing loop's
targets in place and by `goto`, since the C `break` there would leave the inner loop; every loop has a continue label for
this. The walk that attaches the drop of a local moved later to the exits before the move
(`_m3_attach_to_loop_exits`, `src/evaluator/exprs/begin.yo`) enters an inner loop's test and step.
