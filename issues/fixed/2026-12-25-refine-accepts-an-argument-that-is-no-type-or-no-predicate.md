# `refine` accepts a first argument that is no type and a second that is no predicate

**Severity:** S2 — a refinement that states nothing passes `yo check` without a word.

**Status:** FIXED (v0.2.95). Test: `tests/refined-types.test.yo`, "the first argument of `refine` is a type and the second a predicate over it".

## Reproducer

```yo
R :: refine(i32, true);
Q :: refine(i32, logic((fn(x : i32, y : i32) -> bool)(x > y)));
W :: refine(u : i32, true);
f :: (fn(q : Q) -> i32)(q);
main :: (fn() -> unit)({
  consume(f(i32(1)));
});
export(main);
```

`yo check`, v0.2.93: rc 0 and no message. `R` and `Q` are refinements with no predicate, and `W` is a refinement of `unit`. A predicate over another type (`logic((fn(x : bool) -> bool)(x))` for an `i32`) or with a result that is no `bool` is also accepted; it is counted as an unchecked clause, so `yo check` reports a clause that means nothing.

## Cause

`evaluate_refine` (`src/evaluator/builtins/contracts.yo`) noted whether an argument was a type or a function with one parameter, and refused the others under a condition that no argument meets: `!matched && !((ai == 0) || (ai == 1))`, where `ai` is 0 or 1.

## Fix

The first argument must be a type. The second must be a function with one parameter, a `T` or a reference to one, and the result `bool`; that it is a `logic` function was checked already. In the definition of an alias (`Refine(T, p)`) the type and the predicate have no value yet, so only what is known there is judged, and the rest at each instance.
