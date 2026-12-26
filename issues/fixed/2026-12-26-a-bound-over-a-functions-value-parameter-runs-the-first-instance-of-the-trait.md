# A bound over a function's value parameter runs the first instance's member

**Severity:** S1: another impl's member runs, with no diagnostic.

**Status:** FIXED (v0.2.95). Found 2026-12-26 while fixing the value parameters of a generic impl
([the generic-impl case](2026-12-25-a-clause-of-a-generic-impl-runs-the-observer-of-the-first-instance-of-the-trait.md)).
The published v0.2.93 does the same.

Reproducer: `issues/repros/2026-12-26-a-bound-over-a-functions-value-parameter-runs-the-first-instance-of-the-trait.yo`.

```yo
f :: (fn(generic(X : Type, N : usize), x : &X, _a : &Array(u8, N), where(X <: Un(Array(u8, N)))) -> i32)(x.un());
```

`G` implements `Un(Array(u8, 4))`, whose `un` is 4, and `Un(Array(u8, 5))`, whose `un` is 5. `f(&x, &b)` over an
`Array(u8, 5)` must print `5`. It prints `4`.

## Root cause

Two steps, both of which had to be fixed:

- The comptime memo compared `Array(u8, N)` with `Array(u8, 4)` as equal, so the bound `Un(Array(u8, N))` was the module's first
  `Un(Array(u8, 4))`.
- A specialization finds the instance of the bound's trait with `_trait_id_in_env` (`src/evaluator/calls/function.yo`),
  which bound the type variables of the trait's arguments and not the `N` in `Array(u8, N)`, a name in the array's length.

## Fix

The memo compares the names of unbound lengths. `_trait_id_in_env` gives `trait_instance_key` the value that the
specialization binds to each name, unless an inner function's parameter hides it.

One form stays refused:
[`x.over()` through `where(X <: Over(Grid(u8, N)))`](../2026-12-26-a-call-through-a-bound-over-an-instance-over-the-functions-value-parameter-is-ambiguous.md)
is E0616.

## Tests

`tests/generic-trait-instance.test.yo`: "the bound's argument is over the function's value parameter".
