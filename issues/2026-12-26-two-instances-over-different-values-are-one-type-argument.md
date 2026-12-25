# Two instances of one constructor over different values are one type argument

**Severity:** S1: a generic function runs another instance's impl, with no diagnostic. A type passes for another one, and a
valid program that uses both is refused.

**Status:** OPEN. Found 2026-12-26 while looking for the cause of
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
