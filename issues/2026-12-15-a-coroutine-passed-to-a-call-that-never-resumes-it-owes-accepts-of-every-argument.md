# A coroutine passed to a call that never resumes it owes `accepts` of every argument

**Severity:** S3 — a correct program is refuted. A function that passes a coroutine with `accepts(c, a => P)` to any call is refuted unless `P` holds of every argument, even when the callee never resumes it. The verdict fails safe: nothing unsound is proved.

Found by COROUTINES CV-1b (lane `cv1b`, base `integ/v0289` `f06953731`), reviewing ruling 2 as built. Fable ruled on 2026-12-15 that it is acceptable for v0.2.90 and is not narrowed there.

## Reproducer

`tests/spec/fixtures/negative/coro-accepts-passed-never-resumed.yo`:

```yo
pragma(Pragma.Verify);
positive :: (
  fn(ensures(accepts(c, a => (a > i64(0))))) -> (c : Impl(Coroutine(i64)(Yield := i64, Return := unit)))
)(
  coro((first : i64) => {
    mut(x) := first;
    while(true, {
      invariant(true);
      x = yield(x);
    });
  })
);
// Reads its count and never resumes the coroutine it is lent.
count_only :: (fn(generic(C : Type), _c : &C, n : i64, where(C <: Coroutine(i64)), requires(n > i64(0))) -> unit)(());
main :: (fn() -> unit)({
  mut(c) := positive();
  _r := c.resume(i64(1));
  count_only(&c, i64(1));
});
```

`yo verify tmp/fixme.yo --no-cache` (stage 1 of `v0290/cv1b`):

```text
yo: error: verify: 1 function(s) not verified (1 refuted) — see the report above
  ok       fn@tmp/fixme.yo:2 [verify] — 2 obligation(s) proved
  ok       fn@tmp/fixme.yo:13 [verify] — no obligations
  refuted  fn@tmp/fixme.yo:14 [verify]
    fn@tmp/fixme.yo:14/accepts#0@18:3: REFUTED  counter-example: __yo_coro_any_arg2 = #x0000000000000000
```

`drop(c)` is the same call, but today `main` comes out `outside-subset` there instead: `drop`'s body is outside the subset, so the walk stops before the obligation is decided.

## Root cause

Ruling 2 (COROUTINES §6) puts `accepts` where a coroutine flows to a static type that no longer names its creating function. The function's result is an `Impl(Coroutine(R)(…))`, which has no nameable type, so every parameter that can receive it is generic (`C`, `&C`, `Impl(…)`). `_coro_flow_obligations` in `src/verifier/vc.yo` therefore owes `∀ a. P(a)` at every call that receives a coroutine the walk holds (`c`, `&c`, `&mut c`). It does not look at whether the callee can resume it. Only `c.resume(a)` itself (`_coro_resume_term`) is exempt.

## Workaround

Do not pass the coroutine to a call that will not resume it. To release one early, let its scope end instead of calling `drop(c)`. If a callee must receive it, state `accepts` so that it holds of every argument of `R`.

## Fix

Not fixed: CV-2 or later. A narrower trigger needs to know what the callee does with the parameter: either a consumer-side `requires(accepts(c, a => Q))` with `Q ⇒ P` (CV-2), or a fact that a `&C` parameter of a function with no `resume` in its body is never resumed.

## Test

`tests/internal/verifier-negative.test.yo`, "CV-1b: a coroutine passed to a call that never resumes it still owes `accepts` of every argument (ruling 2, pinned)", asserts today's refutation of `main`. The fix flips it to `ok`.
