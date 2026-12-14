# A `coro` in a generic function whose resume type is a type parameter is E0602

**Severity:** S3 — a valid program is rejected at the definition, with a message that names no reason; no unsound program is accepted.

Found on `v0289/coro` (2026-12-14, round 2) while answering the second reader's Q1 (do a generic function's specializations share a `yield`'s node id?), with the round-1 stage 1 (`v89-coro-logs/fx-s1.yo`, built from `53a7db573`).

## Symptom

`tmp/fixme.yo`:

```yo
World :: struct(load : i64);
mk :: (fn(generic(R : Type), _probe : Option(R)) -> Impl(Coroutine(R)(Yield := i64, Return := unit)))(
  coro((first : R) => {
    w := yield(i64(0));
    _v := w;
    yield(i64(1));
    ()
  })
);
main :: (fn() -> unit)({
  mut(d) := mk(Option(i64).None);
  d.resume(i64(3));
});
export(main);
```

```text
error[E0602]: Function body has type coro@tmp/rv2/q1b.yo:4:3, which does not implement required trait (Yield : Type, Return : Type, resume : fn(self : &mut Self, arg : R) -> CoroutineState(Yield, Return)) of the declared result Impl((Yield : Type, Return : Type, resume : fn(self : &mut Self, arg : R) -> CoroutineState(Yield, Return)))
  --> tmp/rv2/q1b.yo:3:50
```

The same function called only at `R = &World`, or at both, gives the same error. A generator in a generic function (`Impl(Iterator(Item := T))`, `tests/generators.test.yo` "a generator in a generic function, at two types") is accepted.

## Root cause (read, not yet traced)

The error is the definition-time trial of a generic body (`src/evaluator/calls/function-type.yo`, the `dg_own_forall_skip` branch: `impl_param_unmet_trait` against the declared `Impl(...)` result). At definition time `R` is the function's binder; the `coro` expression's type is a concrete struct id, so the trial is not skipped as abstract, and the `Coroutine(R)` impl `evaluate_coro` registers for it carries the trial's `R`, which the judgment does not identify with the declared result's `R`. An `Iterator` result names no trait argument, which is why the generator twin passes. To confirm: trace the two `R`s in `impl_param_unmet_trait`.

## Fix

Open. A generic producer is not one of COROUTINES §8's rows; the consumer side (`where(C <: Coroutine(i64)(…))`, `coro-generic-consumer`) works.

## Q1's answer, for the record

Each specialization of a generic function evaluates a fresh-id clone of the body (`clone_expr_fresh_ids`, `src/evaluator/calls/helper.yo`), so two specializations never share a `yield`'s id in `g_yield_reference_modes`. The coroutine side tables are now purged with the others by `_purge_expr_side_tables_at` (`src/expr-info.yo`).
