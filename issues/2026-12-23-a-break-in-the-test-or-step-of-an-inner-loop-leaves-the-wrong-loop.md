# A `break` in the test or step of an inner loop leaves the wrong loop

**Severity:** S1 — the evaluator checks the exit against one loop and the program leaves another.

- Filed 2026-12-23 by the `control` lane of the lowered form.
- Status: open. Seen with a develop stage 1 of 2026-12-23.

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

One of the two has to change. The lowered form follows the evaluator (`lower_while`,
`src/evaluator/yir-build/control.yo`): the exit is the enclosing loop's. Refusing the exit in a test or a step is the
other way out, and leaves nothing to read twice.
