# The right operand of an operator is evaluated twice, so nesting on the right doubles the time of `yo check` per level

**Severity:** S3

**Fixed:** 2026-12-26, v0.2.95.

Found on v0.2.94 while fixing the drop, at the end of a task, of a temporary that was never stored: that temporary comes from the
first of the two evaluations.

## Reproducer

`x + (x + (x + …))` with `x : i32`, and the same with a call around each right operand. Seconds of `yo check` on v0.2.94 (the
import of the prelude is about 7.5 s of each):

| Depth | `(… + x) + x` | `x + (x + …)` | `x + f(x + f(…), x)` | `f(x, f(x, …))` | nested `cond` |
| --- | --- | --- | --- | --- | --- |
| 6 | 7.6 | 7.5 | 8.1 | 9.9 | 8.6 |
| 12 | 7.7 | 7.8 | 9.6 | 9.6 | 9.5 |
| 16 | 8.7 | 15.1 | 35.3 | 9.9 | 8.8 |
| 18 | 8.9 | 37.6 | over 100 | 9.1 | 9.0 |
| 20 | 7.9 | over 100 | over 100 | 8.8 | 8.5 |

Only a right operand of an operator is evaluated twice. A left operand, a call's argument and the arms of a `cond` are not.

## Cause

`src/evaluator/calls/function.yo`, the infix arm of the call evaluation. When the operator has more than one overload for the left operand's
type, `_try_eval_operand_type` evaluates the right operand once to read its type and choose the overload, then puts the
moves back, and the matching of the arguments evaluates the same operand again against the parameter's type. The left operand is
evaluated once and marked (`mark_node_preevaluated`). An operand with an operator inside it repeats this at every level.

The second evaluation is needed only when the first gave no type or a different type from the parameter's: a literal `0` becomes a
`usize` there, and `.Variant` has no type without the parameter's. When the first evaluation gave exactly the parameter's
type, the second gives the same answer.

The first evaluation also leaves its temporary in the scope with a drop scheduled. No emitted statement stores that temporary.

## Fix

The evaluation that reads the type of the right operand is kept, moves included, when the operand has exactly the type of the
chosen overload's parameter (`_operand_evaluation_stands`, `src/evaluator/calls/function.yo`), and the operand is marked as
evaluated, as the left one is.

It is evaluated again, as before, when

- it has another type or none without the parameter's (`0`, `.Variant`);
- both operands name one run-time binding and either operand may move: the left operand of `a + f(&a)` moves `a` when it is
  passed, and the right one is judged after that;
- its type is an open type variable `T` and the slot is `&T`: the call takes an evaluated argument whose type fits the slot for a
  reference value, and an open `T` fits `&T`.

## Not fixed here

An unknown name is reported from the first evaluation. An operand with any other error is still evaluated twice at each level, because
the parameter's type could have made it valid.
See `issues/fixed/2026-12-26-an-operand-that-is-an-error-doubles-the-check-per-level.md`.

## Test

`tests/operator-right-operand.test.yo`: forty levels, which did not end before, and the operands that must be evaluated again.
