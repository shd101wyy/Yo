# A contracted call with an explicit `generic(...)` argument is E0601

**Severity:** S2 (`yo check` and `yo verify` reject a valid program)

Fixed in v0.2.92.

## Reproducer

```yo
bnd :: (fn(generic(N : usize), i : usize, requires(i < N), ensures(r == i)) -> (r : usize))(i);
main :: (fn() -> unit)({
  _p := bnd(generic(usize(4)), usize(3));
});
export(main);
```

v0.2.90's `yo check` accepts it. v0.2.91 stops with E0401 (`Variable "N" not found`), which is
`issues/fixed/2026-12-21-a-generic-functions-clause-cannot-name-its-type-parameter.md`. With that fixed:

```
error[E0601]: Cannot unify incompatible types: "unit" and "usize"
  |
1 | bnd :: (fn(generic(N : usize), i : usize, requires(i < N), ensures(r == i)) -> (r : usize))(i);
  |                                                        ^
```

## Cause

`callsite_bound_arg` (`src/evaluator/builtins/contracts.yo`) and `_call_bound_args` (`src/verifier/vc.yo`) pair the
written arguments of a call with the callee's parameters by position. A leading `generic(...)` group is written among
the arguments and is no parameter's, so every parameter was paired with the argument before its own: `i` got the type
of `generic(usize(4))`, `unit`.

## Fix

Both leave the `generic(...)` group out when they pair arguments with parameters.

Tests: `explicit_binder` in `tests/spec/fixtures/valid/clause-instances.yo` (E0601 before) and its twin in
`negative/clause-instances-false.yo`.
