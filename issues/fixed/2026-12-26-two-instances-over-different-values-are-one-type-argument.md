# Two instances of one constructor over different values are one type argument

**Severity:** S1: a generic function runs another instance's impl, with no diagnostic. A type passes for another one, and a
valid program that uses both is refused.

**Status:** FIXED (v0.2.95). Found 2026-12-26 while looking for the cause of
[the bound that does not compare such an argument](2026-12-26-a-bound-does-not-compare-a-trait-argument-that-is-a-type-with-a-value-parameter.md).
The published v0.2.93 has every case below.

```yo
G :: (fn(comptime(T) : Type, comptime(N) : usize) -> comptime(Type))(struct(cells : Array(T, N)));
P :: (fn(comptime(T) : Type, comptime(N) : usize) -> comptime(Type))(struct(v : T));
W :: (fn(comptime(A) : Type) -> comptime(Type))(struct(w : A));
```

| Case | Expected | Actual |
| --- | --- | --- |
| `h(&p); h(&q)` with `h(x : &X)` generic over `X <: Nm`, `p : P(u8, 4)`, `q : P(u8, 5)`, and an impl of `Nm` for each | each its own impl | both run the first call's |
| A `W(G(u8, 4))` passed as `&W(G(u8, 500))` | E0601 | accepted; its `cells.len()` is 4 |
| A program with a `W(G(u8, 4))` and a `W(G(u8, 5))` | compiles | E0601 `Expected: G(u8, 4)`, `Given: G(u8, 5)` |
| A `P(u8, 4)` passed as `&P(u8, 5)` | E0601 | accepted |

Reproducer of the first case: `issues/repros/2026-12-26-two-instances-over-different-values-are-one-type-argument.yo`.

## Root cause

An instance records its type arguments, and `unit` at the position of a value parameter. The value itself is recorded
nowhere, so two instances over different values have the same type arguments:

- The comptime call memo takes two instances of one constructor with equal type arguments for one argument
  (`_ctfe_types_era_equal`, `src/evaluator/calls/comptime-fn.yo`), so `W(G(u8, 5))` is the instance made for `W(G(u8, 4))`.
- `are_types_compatible` (`src/types/compatibility.yo`) compares the type arguments and then the fields. When no field
  mentions the value, nothing differs. The specialization cache asks the same question.
- `type_key` (`src/types/type-key.yo`) renders the type arguments and the fields, so the method caches had one entry for
  both.

## Fix

- The constructor's mint records the value arguments of the instance, by its id (`register_nominal_value_args`,
  `src/types/creators.yo`). An unbound value parameter is recorded as open.
- The memo, `are_types_compatible` and `type_key` read the record. The memo takes a known value and an open one for two
  arguments; compatibility does not tell them apart, since a definition's copy of a type can hold the open one.
- The memo compares the names of unbound lengths too: `Un(Array(u8, N))` in a bound was the first `Un(Array(u8, 4))` of the
  module.
- An impl of `P(T, 4)` no longer answers for `P(u8, 5)` (`_root_shapes_could_match`, `src/evaluator/values/impl.yo`).

## Tests

`tests/generic-instantiation-compat.test.yo`: "two instances over different values are two types", and "a function and a
method specialized for two values run each its own impl".
