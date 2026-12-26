# A bound does not compare a trait argument that is a type with a value parameter

**Severity:** S1: a bound that no impl meets is accepted, and another instance's member runs, with no diagnostic.

**Status:** OPEN. Found 2026-12-26 by the tests of
[the generic-impl case](fixed/2026-12-25-a-clause-of-a-generic-impl-runs-the-observer-of-the-first-instance-of-the-trait.md).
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

An instance of a generic struct or enum records its type arguments, and `Type` at the position of a value parameter: the
value is not in the type's arguments. `type_mentions_open_parameter` (`src/types/utils.yo`) so counts `_Grid(u8, 4)` as open,
`trait_instance_key` answers with no key, and `_entry_is_of_instance` (`src/evaluator/values/impl.yo`) accepts what it
cannot compare.

## Fix direction

Record the value arguments of a nominal instance beside its type arguments, as `register_trait_value_args` does for a trait,
and compare them in the instance's key. Until then, a pair whose constructors differ (`u8` and `_Grid(…)`) can already be told
apart without the values.
