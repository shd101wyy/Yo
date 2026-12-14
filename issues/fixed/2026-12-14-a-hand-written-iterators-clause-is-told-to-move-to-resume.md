# A `yields` clause on a hand-written iterator is told it is on a coroutine

**Severity:** S2 — a `yields` clause on a function that returns a hand-written iterator was read as a coroutine clause: it is E0948 that names the wrong construct and gives a repair that does not apply ("does not end in a `coro` expression", "state a hand-written coroutine's contract on its `resume`", for a type that has a `next` and no `resume`). After the G15b merge a hand-written iterator's clause is accepted (a `subset-error` in `yo verify`, GENERATORS §7), so the misreading rejects a valid program. Found and fixed on the lane branch `v0289/coro3`, never released.

## Reproducer

`tests/generators/spec/yields-hand-written.yo` (`count :: (fn(n : i32, …, ensures(yields(g, v => (v >= i32(0))))) -> (g : Count))`, `Count` a struct that implements `Iterator`), with the stage 1 of `679ef41da`:

```text
error[E0948]: This `yields` clause is on a function whose body does not end in a `coro` expression: nothing would check it at each step.
   --> ./tests/generators/spec/yields-hand-written.yo:21:54
help: state a hand-written coroutine's contract on its `resume`
```

`tests/internal/verifier-assumed.test.yo` failed on it (exit 6).

## Root cause

`splice_yields_checks` (`src/evaluator/builtins/gen.yo`) decided whether the result is an iterator by looking for an `Item := T` in the result type's text (`_assoc_type_expr`). A result written as a named type (`-> (g : Count)`) has none, so every such result read as a coroutine. The same test chose "item" or "value" in the E0948 for a clause nested in a larger predicate (`_clause_is_about`).

## Fix

`splice_yields_checks` receives the result's evaluated type and reads its kind as `evaluate_yields` does: a `coro` body's coroutine, or a type with a `Yield` and no `Item` (a hand-written coroutine), is a coroutine; anything else is an iterator. Both the E0948 for a hand-written coroutine and the nested-clause message take that answer; a hand-written iterator's clause is not an error (`splice_yields_checks` leaves its body unchanged).

## Tests

`tests/internal/verifier-assumed.test.yo`, "a yields clause on a hand-written iterator's result is outside the subset, never ok (no solver needed)": fails before (E0948 naming `coro`), passes after. `tests/coroutines.test.yo`'s hand-written coroutine case keeps "does not end in a `coro` expression".
