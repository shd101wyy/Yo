# A right operand that is an error is evaluated twice, so an error below nested operators doubles the time of `yo check` per level

**Severity:** S3

**Status:** fixed (v0.2.96)

Found 2026-12-26 while fixing [the right operand of an overloaded operator is evaluated
twice](fixed/2026-12-26-the-right-operand-of-an-overloaded-operator-is-evaluated-twice.md), which covers operands without an error.

## Reproducer

`x + (x + (x + … nope))` with `x : i32` and no `nope`. User instructions of `yo check` (v0.2.95 at `236fff31d4`; about 16 G are the
prelude):

| Depth | ends in `x` | ends in `nope` |
| --- | --- | --- |
| 8 | 16.4 G | 19.0 G |
| 12 | 17.3 G | 58.8 G |
| 14 | 20.3 G | 186.1 G |

The error is right in every case (E0401).

## Cause

`src/evaluator/calls/function.yo`, the infix arm. An operand whose first evaluation fails has no type, so the first overload is taken and
the operand is evaluated again against its parameter. That is needed for `.Variant`, which is an error only without a type. Any other error
is found again, and every operator inside the operand does the same.

## Fixed for an unknown name

No type makes a name known, so an E0401 of the first evaluation is reported as it is (`_is_unknown_name_error`, v0.2.95). The table above
is from before that.

## What is left

Every other error (E0901, E0605, E0610, …) is still found again at each level. Whether the parameter's type could have repaired one is not
known from its code: the variant of an enum and a type mismatch share theirs with errors that stay.

## Fix (2026-12-27)

An operator evaluates its right operand once to choose an overload, and, when that fails, again against the parameter
of the overload it takes. Both evaluations did the same below every level. The error an operator call raises on an
operand of a settled type (not a literal's `comptime_int` and not a type variable) was found with the other operand
judged against its parameter, so no enclosing operator gets another answer: it is recorded
(`g_settled_operand_error`, `src/evaluator/calls/function.yo`), and the enclosing probe that receives it reports it
as it is, as it does an unknown name. An operand that only the parameter can type (`.Variant`) is still evaluated
again.

A nest whose left operands are all literals (`1 + (1 + (1 + bad))`) is not settled and still costs both evaluations.

Test: `tests/operator-right-operand.test.yo`, "an error below nested operators is found once" (forty levels of three
kinds of error; it did not end before).
