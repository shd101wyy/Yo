# A three-argument `while` whose body ends in `return` or `break` loses its step, so a `continue` loops forever

**Severity:** S2 — a loop that skips elements with `continue` and ends its body in `return(...)` (a linear search) never advances past the first skipped element: the program hangs with no diagnostic.

- Filed: 2026-12-18 by the v0.2.92 lane v121, while landing VERDICTS-121 Q3: `check_decided_requires_for_call` was written in this shape and made `yo check` of any program importing `std/fmt` hang.
- Status: fixed in the same branch (`v0292/v121`).

## Reproducer

```yo ignore
first_above :: (fn(xs : &Array(i32, 4), floor : i32) -> i32)({
  (mut(i) : usize) = usize(0);
  while(i < usize(4), i = (i + usize(1)), {
    if(xs(i) <= floor, {
      continue;
    });
    return(xs(i));
  });
  i32(-1)
});
```

`first_above(&[i32(1), i32(2), i32(7), i32(9)], i32(5))` never returns. The emitted C has the continue label and no step:

```text
      goto continue_first_above_r3c2_n1;
      ...
    } // end begin block (loop body)
  continue_first_above_r3c2_n1:;
  }
```

The same holds when the body ends in `break`.

## Root cause

`evaluate_while` (`src/evaluator/exprs/while.yo`) handles a body that never completes normally by its control-flow flags, in the order `return`, `break`, `continue`, and the first two arms return before the step is evaluated. A `continue` under a branch sets no flag on the body (a `cond` whose other arm falls through clears it), so the reproducer's body carries only `return` and took the `return` arm: the step never got an `ExprInfo`, `generate_step_expression` emitted nothing after the continue label, and each `continue` jumped back to the condition with the counter unchanged. A body whose flags hold both (every arm of a branch leaves) took the same arm.

## Fix

Before the `return` and `break` arms, a body that leaves by `return` or `break` and either carries the `continue` flag or holds a `continue` of this loop has its step evaluated (in its own begin frame, with `_append_step_save_drop`, as the `continue` arm does), so codegen emits it after the continue label. `expr_contains_own_continue` (`src/expr-traversal.yo`) asks the tree: a nested `while` or `for` owns the `continue`s in it, and a closure body is a boundary.

The seed that builds stage 1 still has the defect, so compiler code that needs this shape must avoid it until the seed carries the fix; `check_decided_requires_for_call` (`src/evaluator/calls/helper.yo`) ends its loop body in an `if` for that reason.

## Test

`tests/loop-body-return-drops.test.yo`, "a continue reaches the step when the loop body ends in return or break": hangs before the fix, passes after.
