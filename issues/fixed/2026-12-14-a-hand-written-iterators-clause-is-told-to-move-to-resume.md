# A `yields` clause on a hand-written iterator is told it is on a coroutine

**Severity:** S3 — the E0948 for a `yields` clause on a function that returns a hand-written iterator names the wrong construct and gives a repair that does not apply: "does not end in a `coro` expression" and "state a hand-written coroutine's contract on its `resume`", for a type that has a `next` and no `resume`.

## Reproducer

`tests/generators/spec/yields-hand-written.yo` (`count :: (fn(n : i32, …, ensures(yields(g, v => (v >= i32(0))))) -> (g : Count))`, `Count` a struct that implements `Iterator`), with the stage 1 of `679ef41da`:

```text
error[E0948]: This `yields` clause is on a function whose body does not end in a `coro` expression: nothing would check it at each step.
   --> ./tests/generators/spec/yields-hand-written.yo:21:54
help: state a hand-written coroutine's contract on its `resume`
```

`tests/internal/verifier-assumed.test.yo`, "a per-step clause is a subset-error until its proof, and E0948 on a hand-written iterator", failed on it (exit 6).

## Root cause

`splice_yields_checks` (`src/evaluator/builtins/gen.yo`) decided whether the result is an iterator by looking for an `Item := T` in the result type's text (`_assoc_type_expr`). A result written as a named type (`-> (g : Count)`) has none, so every such result read as a coroutine. The same test chose "item" or "value" in the E0948 for a clause nested in a larger predicate (`_clause_is_about`).

## Fix

`splice_yields_checks` receives the result's evaluated type and reads its kind as `evaluate_yields` does: a `coro` body's coroutine, or a type with a `Yield` and no `Item` (a hand-written coroutine), is a coroutine; anything else is an iterator. Both messages take that answer.

## Tests

`tests/internal/verifier-assumed.test.yo`, "a per-step clause is a subset-error until its proof, and E0948 on a hand-written iterator (no solver needed)": fails before (the message names `coro`), passes after. `tests/coroutines.test.yo`'s hand-written coroutine case keeps "does not end in a `coro` expression".
