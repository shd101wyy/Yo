# A bound does not compare a trait argument that is a type with a value parameter

**Severity:** S1: a bound that no impl meets is accepted, and another instance's member runs, with no diagnostic.

**Status:** FIXED (v0.2.95). Found 2026-12-26 by the tests of
[the generic-impl case](2026-12-25-a-clause-of-a-generic-impl-runs-the-observer-of-the-first-instance-of-the-trait.md).
The published v0.2.93 does the same.

Reproducer: `issues/repros/2026-12-26-an-impl-whose-trait-argument-is-a-type-over-a-value-parameter-meets-every-bound.yo`.

```yo
_Grid :: (fn(comptime(T) : Type, comptime(N) : usize) -> comptime(Type))(struct(cells : Array(T, N)));
impl(generic(T : Type, N : usize), Array(T, N), Wrap(_Grid(T, N))(wrap : (fn(self : &Self) -> i32)(i32(6))));
wrap_u8 :: (fn(generic(X : Type), x : &X, where(X <: Wrap(u8))) -> i32)(x.wrap());
```

`Array(u8, 4)` implements `Wrap(_Grid(u8, 4))` alone. `wrap_u8(&a)` must be E0602. It runs and gives 6.

The same with the type on the other side: `where(X <: Un(A))` with `X` a `_Grid(u8, 4)`, which implements `Un(Self)`, and
`A` a `_Grid(u8, 5)` is accepted.

An `Array(T, N)` as the argument, and a trait's own value argument (`Tag(N)`), are compared.

## Root cause

Two causes, one for each side:

- `Wrap(u8)`: an impl's `Wrap(_Grid(T, N))` stayed open, because the match bound `N` as a length and nowhere else, and an open
  argument is not compared.
- `Un(_Grid(u8, 5))`: the comptime memo took it for `Un(_Grid(u8, 4))`. That is
  [a bug of its own](2026-12-26-two-instances-over-different-values-are-one-type-argument.md): `_Grid(u8, 4)` is not open.

## Fix

`trait_instance_key` (`src/types/type-key.yo`) names an instance by its constructor, its type arguments and its value
arguments, which are recorded beside the type (`nominal_value_args`), and takes the values that the match gave the impl's
binders.

## Tests

`tests/generic-trait-instance.test.yo`: `_wrap_u8`, `_wrap_grid_5` and the `_un_of` rows over `_Grid` and `_Row`.
