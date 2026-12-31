# The wall on the value of an assignment hides a wrong result type

**Severity:** S3: the program is rejected as it must be, with the wrong diagnostic.

**Found:** 2026-12-24, by the lane that added the wall (develop `b8d6b1d679`).

**Status: FIXED** in v0.2.94.

## Reproducer

```yo ignore
store :: (fn(generic(o : Origin), h : &mut Option(&(str, o)), v : &(str, o)) -> unit)({
  h.* = .Some(v)
});
```

The `;` after the assignment is missing, so the body has the type `Option(&str)` and the function returns `unit`. The diagnostic was E0923, "Cannot use the value of this assignment", with a repair that calls `replace`. Before the wall it was E0604, "Function body has type `Option(&str)`, but the declared result type is `unit`", which is the mistake.

## Root cause

`reject_used_assignment_loan` (`src/evaluator/exprs/begin.yo`) runs when the evaluation of a body ends, and it reads the body's value as used. The check of the result type runs after that, in the caller.

## Fix

A body whose value has a type that the declared result type refuses is not a use of the value: `_result_type_rejects` asks the conditions of the E0604 check, and the wall then judges only the uses inside the body. Where E0604 does not decide (a result with an open type variable), the wall stays.

## Test

`tests/origins/unsound/assign-value-unit-result.yo` and `assign-value-unit-result-generic.yo`: E0923 before, E0604 now.

A closure body of this shape that assigns a captured holder is E0912 (the value holds a local of the enclosing function), with the wall and without it.
