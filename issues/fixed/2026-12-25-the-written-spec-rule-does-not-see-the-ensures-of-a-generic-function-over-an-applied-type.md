# The written-spec rule does not see the `ensures` of a generic function over an applied type (E0953)

**Severity:** S3 — a function that states its result is refused in a package with a `spec-baseline.tsv`; a body that is
one expression, or a line in the file, is a way round.

**Fixed (2026-12-31):** `yo check` accepts the reproducer in a package with a spec baseline (ef3a0ea45d, v0.2.97). Pinned by `append_all` in `tests/cli-cases/written-specs-are-checked-without-a-solver`.

Found 2026-12-25 by the YIR lanes: `_tail` of `src/evaluator/yir-build/calls.yo`.

## Reproducer

A package with an empty `spec-baseline.tsv` beside its `yo.toml`, and `src/main.yo`:

```yo
{ ArrayList } :: import("std/collections/array-list");
plain :: (fn(generic(T : Type), items : &ArrayList(T), ensures(n <= items.len())) -> (n : usize))({
  mut(n) := items.len();
  n = usize(0);
  n
});
main :: (fn() -> unit)({
  mut(xs) := ArrayList(i32).new();
  xs.push(i32(1));
  _n := plain(&xs);
});
export(main);
```

`yo check ./src`, with a compiler of 6a1502a126:

```text
error[E0953]: `plain` has no written spec: no `ensures` clause states what it returns, and its body is no definition: it holds a loop, an assignment, a `mut(...)` binding, an early return, a `panic`, an `assert` or an `unsafe(...)`
   --> src/main.yo:2:1
```

The same function with the parameters `x : &T, n : usize` and the clause `ensures(r >= n)` passes, with or without
`where(T <: Clone)`.

## Root cause

Not found. The message is the one for a function with no `ensures` at all, so the function is judged from the list of
generic functions with no contract (`generics`, `SpecOnlyFn`, `src/verifier/driver.yo`), not from its own task.
