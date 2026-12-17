# A caller of a coroutine function with per-step clauses is reported as calling an uncontracted callee

**Severity:** S3 — a wrong cause in a `subset-error` report. The outcome is sound (`subset-error`, never `ok`); the text names the clause `accepts(...)` as "an uncontracted, untyped callee" instead of saying that the consumer side of `accepts`, `yields` and `completes` is COROUTINES CV-1b.

Found by LEXICAL_HANDLERS LH-4 (branch `v0290/lh4`, base `integ/v0289` `f06953731`), on the `t01` fixture `tests/generators/spec/coro-handler-ends-early.yo`, with a stage 1 of `f06953731` built by the v0.2.88 seed.

## Reproducer

```yo
pragma(Pragma.Verify);
clamp_body :: (
  fn(
    x : i32,
    ensures(accepts(c, a => (a <= i32(10))), yields(c, (a, v) => (v > a)), completes(c, (a, r) => (r <= i32(10))))
  ) -> (c : Impl(Coroutine(i32)(Yield := i32, Return := i32)))
)(
  coro({ x }(limit : i32) => cond((x <= limit) => x, true => yield(x)))
);
clamp :: (fn(x : i32, ensures(r <= i32(10))) -> (r : i32))({
  mut(c) := clamp_body(x);
  match(
    c.resume(i32(10)),
    .Yielded(_) => i32(99),
    .Complete(r) => r
  )
});
```

`yo verify tmp/fixme.yo`:

```text
  subset   fn@tmp/fixme.yo:5 [verify] — cannot verify: `accepts`, `yields` and `completes` are checked at run time; their proofs are COROUTINES CV-1b

  subset   fn@tmp/fixme.yo:9 [verify] — cannot verify: call to an uncontracted, untyped callee
           accepts(c, a => (a <= i32(10)))
```

The same caller of a `coro` function with no clauses gets the right cause: "call to a callee without contracts (not spec-transparent: its body is outside the verifier subset (a `coro` body (its proofs are COROUTINES CV-1b)))".

## Root cause (read from the report and `src/verifier/vc.yo`, not traced)

At the call `clamp_body(x)` the walk assumes the callee's `ensures`, and translates each clause as an expression. `accepts(c, …)` is a call to the builtin `accepts`, which has no `FuncVal` and no recorded lowering, so it reaches the last arm of the call translation in `src/verifier/vc.yo` (`_fail_subset(ctx, "call to an uncontracted, untyped callee", e)`). The creating function's own task names the right cause (`_yields_clause_construct` in `src/verifier/driver.yo`); nothing does on the caller's side. G15b handles a `yields` clause on a generator's consumer; CV-1b is the coroutine's consumer side (COROUTINES §6, the table's "Consumer side (CV-1b)" column).

## Fix

COROUTINES CV-1b (v0.2.90, lane `cv1b`). At a call to a function whose `ensures` holds per-step clauses, `_callee_call_term` in `src/verifier/vc.yo` leaves `accepts`, `yields` and `completes` out of the facts it assumes and records the coroutine the call hands back under the call's result term (`coro_values`). `c.resume(a)` on that coroutine (`_coro_resume_term`) owes each `accepts` clause of `a` and puts `.Yielded(v) ⇒ yields(a, v)` and `.Complete(r) ⇒ completes(a, r)` on the path for the state it returns (`_coro_state_facts`), so no clause is translated as a call. The creating function's own task proves the clauses at the steps of its body.

## Test

`tests/spec/fixtures/negative/coro-handler-ends-early.yo` (LH-4's `t01`, moved from `tests/generators/spec/`; `tests/generators/spec.tsv`) and its case in `tests/internal/verifier-negative.test.yo`: `clamp_body` proves its three clauses, `clamp_answered` proves from `completes`, and `clamp` is refuted at its `ensures`. Before the fix all three were `subset-error` with the text above.
