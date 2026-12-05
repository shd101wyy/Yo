# A contracted trait member bound to a named function that declares no clause

**Kind:** design question: an open decision, not a defect.

**Status:** OPEN. Found 2026-12-05 while fixing `issues/fixed/2026-12-05-an-inherited-trait-contract-is-not-asserted-at-run-time.md`.

## The shape

```yo
Clock :: trait(
  now : (fn(self : Self, floor : i64, ensures(t >= floor)) -> (t : i64))
);
now_impl :: (fn(self : i32, floor : i64) -> i64)(i64(self));
impl(i32, Clock(now : now_impl));
```

A member written as a literal inherits the member's contract: its body asserts the clauses and its verify task proves them. `now_impl` is not a literal the trait entry evaluates. It was defined, and its body spliced, before the `impl`, and the same function is also called directly as `now_impl(…)`.

Today, in a `verify`/`verify+` module, `register_impl_inheritance_task` plants the trait's clauses on `now_impl`'s FuncVal and registers an `impl-inherits@…` task that proves its body against them. So a direct caller of `now_impl` also assumes the `ensures`, and must prove the `requires`. Nothing asserts the clauses at run time, so a `verify+` subset failure on that task has no assert to fall back to. In `runtime` mode nothing happens at all.

## Options

1. **Reject the shape.** A contracted trait member bound to a function that declares no clause is an error that names both: write the clauses on `now_impl` (the variance task then checks them against the trait's), or implement the member with a literal. The contract is then visible where the function is defined, and every caller sees the same contract.
2. **Synthesize a wrapper.** The trait entry binds the member to a new literal `(fn(<now_impl's parameters>) -> R)(now_impl(<parameters>))` that inherits the clauses. Direct calls of `now_impl` stay uncontracted. This is one more emitted function per such member, and the binding becomes implicit code.
3. **Keep today's planting** and stop printing the `verify+` fallback line for this task. The run-time gap stays.

## Recommendation

Option 1. It is the explicit choice: the contract is written where the function is defined, and one function has one contract. Option 2 makes a call through the trait and a direct call of the same function behave differently. Option 3 leaves a contract that a caller assumes and nothing checks.
