# A type function answers a refined argument with the instance over its plain type, and the refinement is gone

**Severity:** S2 — a written refinement is neither checked nor counted as unchecked, and which one is kept depends on the order of the program.

**Status:** FIXED (v0.2.95). Test: `tests/refined-types.test.yo`, "a type function answers each refinement by itself" and "lists of a type and of its refinements in one program".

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

`ArrayList(Pos)` after `ArrayList(i32)` was the type `ArrayList(i32)` for the same reason.

## Cause

The memo of a type function's calls (`src/evaluator/calls/comptime-fn.yo`) compared its arguments with `are_types_compatible_exact`, which takes the outermost refinement off both sides first. `Wrap(Pos)` was the call `Wrap(i32)`, which had an answer.

The cache of specialized functions had the same comparison (`eval_value_eq`, `src/value.yo`): `first(&pos)` of an `ArrayList(Pos)` took the specialization of `first(&plain)`.

## Fix

The memo and the cache compare with `are_types_identical` (`src/types/compatibility.yo`), which reads the refinements. Two consequences are part of the fix:

- A tuple and an array hold values in place, so a refinement of a part flows as one of the whole value does: `(a, b)` is a `Tuple(i32, Pos)`. `HashMap(i32, Pos).insert` writes such a tuple.
- A constructor of traits takes the type under a refinement: `Eq(Pos)` is `Eq(i32)`. A type implements the one exactly when it implements the other.
