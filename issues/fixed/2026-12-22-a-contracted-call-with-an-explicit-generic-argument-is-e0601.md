# A contracted call with an explicit `generic(...)` argument is E0601

**Severity:** S2 (a valid program is rejected by `yo check`, `yo verify` and `yo build`; there is no workaround but
dropping the contract or the explicit argument)

## Reproducer

```yo
bnd :: (fn(generic(N : usize), i : usize, requires(i < N), ensures(r == i)) -> (r : usize))(i);
main :: (fn() -> unit)({
  _p := bnd(generic(usize(4)), usize(3));
});
export(main);
```

v0.2.90's `yo check` accepts it. v0.2.91 stops with E0401 (`Variable "N" not found`), which is
`issues/fixed/2026-12-21-a-generic-functions-clause-…`. With that fixed:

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
