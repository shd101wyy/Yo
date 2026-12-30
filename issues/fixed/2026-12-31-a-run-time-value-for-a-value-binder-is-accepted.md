# A run-time value written for a value binder is accepted, and the C does not compile

**Severity:** S2 (a wrong program passes `yo check`)

**Found:** 2026-12-31, next to
[the bodies without a verdict](2026-12-31-the-loan-pass-has-no-verdict-on-three-kinds-of-right-bodies.md).
**Fixed:** in the pull request that adds this file.

## Reproducer

```yo
{ println } :: import("std/fmt");
up :: (fn(generic(N : usize), acc : usize) -> usize)((acc + N));
main :: (fn() -> unit)({
  (n : usize) = usize(4);
  println(&up(generic(n + usize(1)), usize(5)));
});
export(main);
```

`yo check` accepts it. `yo compile` ends with

```text
error: use of undeclared identifier '__yo_v_N'
```

With `generic(n)` the error was E0610 inside the callee, `No matching call found for operator "+" with receiver type
"Type"`, and a callee that does not read `N` was accepted.

## Cause

`evaluate_written_type_args` (`src/evaluator/calls/helper.yo`) kept a written argument when it had a value, an unknown
one of run time (`n + usize(1)`) included, and dropped the others (`n`), so that `N` was a type variable.

## Repair

The argument of a value binder is a value known at compile time, or, in the definition-time trial of a generic
function, one computed from a binder that has no value yet. Any other is E1101 at the argument.

Test: "a value binder takes a value known at compile time" in `tests/explicit-type-args.test.yo`.
