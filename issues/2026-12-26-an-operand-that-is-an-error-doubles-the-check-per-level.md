# A right operand that is an error is evaluated twice, so an error below nested operators doubles the time of `yo check` per level

**Severity:** S3

**Status:** open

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
