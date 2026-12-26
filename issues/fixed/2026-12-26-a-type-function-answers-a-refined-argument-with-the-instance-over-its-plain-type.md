# A type function answers a refined argument with the instance over its plain type, and the refinement is gone

**Severity:** S2 — a written refinement is neither checked nor counted as unchecked, and which one is kept depends on the order of the program.

**Status:** FIXED (v0.2.95). Tests: `tests/refined-types.test.yo`, "a type function hands each refinement on", and `tests/cli-cases/check-counts-a-refinement-behind-a-type-function`.

## Reproducer

```yo
Pos :: refine(i32, logic((fn(x : i32) -> bool)(x > i32(0))));
Wrap :: (fn(comptime(T) : Type) -> comptime(Type))(T);
plain :: (fn(x : Wrap(i32)) -> i32)(x);
want :: (fn(x : Wrap(Pos)) -> i32)(x);
main :: (fn() -> unit)({
  (v : i32) = i32(-5);
  _a := want(v);
});
export(main);
```

`yo check`, v0.2.93, says nothing about `want`. Without the line of `plain` it reports the refinement:

```
contracts: 1 clause(s) unchecked — nothing checks them at run time, and no command proves them in this release
  fn@main.yo:3 refine#0
```

## Cause

The memo of a type function's calls (`src/evaluator/calls/comptime-fn.yo`) compared its arguments with `are_types_compatible_exact`, which takes the outermost refinement off both sides first. `Wrap(Pos)` was the call `Wrap(i32)`, which had an answer.

The cache of specialized functions had the same comparison (`eval_value_eq`, `src/value.yo`).

## Fix

The memo and the cache compare with `are_types_identical` (`src/types/compatibility.yo`): the same types, with the same refinements on them. A type function that hands its argument on keeps the refinement of each call.
