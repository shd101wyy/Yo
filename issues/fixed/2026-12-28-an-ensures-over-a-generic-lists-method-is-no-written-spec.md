# E0953 for a generic function whose `ensures` calls a method on `ArrayList(T)`

**Severity:** S3: a right program is refused, only in a package with a spec baseline; the clause itself runs.

**Fixed (2026-12-31):** `yo check` accepts the reproducer in a package with a spec baseline (ef3a0ea45d, v0.2.97). Pinned by `append_all` in `tests/cli-cases/written-specs-are-checked-without-a-solver`.

```yo
{ ArrayList } :: import("std/collections/array-list");
count :: (fn(generic(T : Type), list : &ArrayList(T), ensures(n == list.len())) -> (n : usize))({
  mut(k) := usize(0);
  k = list.len();
  k
});
main :: (fn() -> unit)({
  xs := ArrayList(i32).new();
  _n := count(&xs);
});
export(main);
```

With an empty `spec-baseline.tsv` beside `yo.toml`, `yo check src/main.yo` says:

```
error[E0953]: `count` has no written spec: no `ensures` clause states what it returns, and its body is no definition: it holds a loop, an assignment, a `mut(...)` binding, an early return, a `panic`, an `assert` or an `unsafe(...)`
```

A clause that calls no method on a value of a type over `T` (`ensures(n == usize(1))`) counts. The clause above is asserted at run time: with `ensures(n == usize(77))` the program ends with "ensures failed".

## Cause

For a generic function the clauses are evaluated once at the definition, and one that does not evaluate there is left out of the task (`_soft_evaluated_for_verify`, `src/evaluator/calls/function-type.yo`). `_spec_gap` (`src/verifier/driver.yo`) reads the clauses of the task and not the written ones (`get_func_ensures_exprs`), so it finds none. Why `list.len()` does not evaluate there is not known: the reason is kept (`pred_clause_failure`) and E0953 does not print it.

## Expected

The rule judges the written clauses. `_fit` in `src/yir/body.yo` says what it leaves through a result of its own until then.
