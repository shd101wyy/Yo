# An impl with clauses of its own that names a result or a parameter in another way than the trait is E0401

**Severity:** S3: a valid program is refused, with a message about the trait's text that does not name the impl.

**Status:** FIXED 2027-01-01 (v0.2.100). Found by the prover's fourth reader.

## Reproducer

```yo
T :: struct(k : i32);
A :: trait(val : (fn(self : &Self, n : i32, requires(n > i32(0)), ensures(r == n)) -> (r : i32)));
impl(
  T,
  A(
    val : (fn(self : &Self, m : i32, requires(m > i32(0)), ensures(z == m)) -> (z : i32))(m)
  )
);
main :: (fn() -> unit)(());
export(main);
```

```
error[E0401]: Variable "n" not found.
 --> names.yo:2:53
```

With `m` renamed to `n` it is the same error for `"r"`. An impl that writes no clause of its own takes the trait's, renamed to its own names, and was accepted.

## Root cause

`register_impl_variance_task` (`src/evaluator/builtins/contracts.yo`) compares the two contracts: the trait's `requires` must imply the impl's, and the impl's `ensures` the trait's. It read both in one environment that held the impl's names alone.

## Fix

It takes the trait's clauses as `inherited_contract_clauses` spells them for an impl without clauses: a name of the trait's signature stands for the impl's at that position.

## Test

`tests/cli-cases/check-an-impl-names-a-result-in-another-way-than-the-trait`: other names for the result, for a parameter, and the trait's own two names swapped. `tests/spec/fixtures/valid/trait-variance.yo` and `tests/spec/fixtures/negative/trait-variance-false.yo` have such names now, so the solver in CI compares the clauses through them.
