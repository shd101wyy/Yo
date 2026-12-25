# A bound over a function's value parameter runs the first instance's member

**Severity:** S1: another impl's member runs, with no diagnostic.

**Status:** OPEN. Found 2026-12-26 while fixing the value parameters of a generic impl
([the generic-impl case](fixed/2026-12-25-a-clause-of-a-generic-impl-runs-the-observer-of-the-first-instance-of-the-trait.md)).
The published v0.2.93 does the same.

Reproducer: `issues/repros/2026-12-26-a-bound-over-a-functions-value-parameter-runs-the-first-instance-of-the-trait.yo`.

```yo
f :: (fn(generic(X : Type, N : usize), x : &X, _a : &Array(u8, N), where(X <: Un(Array(u8, N)))) -> i32)(x.un());
```

`G` implements `Un(Array(u8, 4))`, whose `un` is 4, and `Un(Array(u8, 5))`, whose `un` is 5. `f(&x, &b)` over an
`Array(u8, 5)` must print `5`. It prints `4`.

## Root cause

A specialization finds the instance of the bound's trait with `_trait_id_in_env` (`src/evaluator/calls/function.yo`),
which binds the type variables of the trait's arguments (`Un(I)` at `I := bool`). The `N` in `Array(u8, N)` is a name in
the array's length, not a type variable, so it stays unbound, no instance is found, and the first candidate of the
trait's constructor is taken.

## Fix direction

Bind the lengths too (`subst_add_len_var`), each from the value that `env` gives its name, as `_entry_instance_key`
(`src/evaluator/values/impl.yo`) does for an impl's binders. A bound that is still open where a body is specialized,
with more than one candidate instance, should be an error instead of the first candidate.
