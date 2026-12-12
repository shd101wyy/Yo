# A `yields` clause that nothing checks is accepted in silence

**Severity:** S2 — a stated contract is violated at run time, the program exits 0, and `yo verify` says the clause is an assert at each `yield`.

## Symptom

Found by VERDICTS-118 (probes `f1`, `f2`, `f3`, on the v0.2.89 C-1 build, which carries G15a). Each of these programs yields 1, 0 and then -1 against `yields(g, v => (v >= i32(0)))`, prints the three items and exits 0:

```yo ignore
// f2: the body binds a local before its `gen` expression.
nonnegative :: (fn(n : i32, ensures(yields(g, v => (v >= i32(0))))) -> (g : Impl(Iterator(Item := i32))))({
  k := n;
  gen({ k }() => { … yield(i32(1) - i); … })
});
// f3: the clause is inside a conjunction.
nonnegative :: (fn(n : i32, ensures((n >= i32(0)) && yields(g, v => (v >= i32(0))))) -> (g : Impl(Iterator(Item := i32))))(gen(…));
```

The third shape, `f1`, puts the clause on a function that returns a hand-written iterator. G15a accepted it by design and reported it outside the verifier's subset.

## Root cause

- `splice_yields_checks` found the generator only when the function body was exactly one expression (`_body_gen_call`). The verifier's construct string asked only that the body *end* in `gen` (`_tail_is_gen`). So `f2`'s body got no check, while `yo verify` described one.
- Clauses were collected only as whole `ensures` arguments. A `yields` inside `&&` was collected by neither the splice nor the wrapper, because the wrapper does not splice a clause that holds a ghost-only form.

## Fix

COROUTINES CV-1a (VERDICTS-118, amendment 3: a clause no check reaches is E0948, never silence):

- The splice accepts a body that ends in its `gen` or `coro` expression after other statements (`_body_suspendable_tail`). The statements run first, then the `old(...)` snapshots, then the generator is made.
- A per-step clause below the root of an `ensures` predicate is E0948: "part of a larger `ensures` predicate, where nothing checks it".
- A clause on a function whose body does not end in a `gen` or `coro` expression is E0948. The help says to state a hand-written iterator's contract on its `next`.

## Tests

- `tests/cli-cases/contracts-runtime-yields-checks-after-a-statement`: `f2`'s body now stops at the third item with `yields failed`.
- `tests/generators.test.yo`, "a yields clause no check reaches, or that cannot run, is E0948": the `&&` shape.
- `tests/internal/verifier-assumed.test.yo`: `yields-hand-written` is E0948.
