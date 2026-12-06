# A contracted trait member bound to a named function that declares no clause

**Kind:** design question: a decision, not a defect.

**Status:** DECIDED 2026-12-06: option 1, reject. Implemented as E0633 on `fix/inherited-contract-asserted`. Found 2026-12-05 while fixing `issues/fixed/2026-12-05-an-inherited-trait-contract-is-not-asserted-at-run-time.md`.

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

## Decision (2026-12-06)

Option 1, reject. A trait member that carries a contract may not be implemented by a named function that declares no clause: the trait's contract would be silently unasserted at run time, which is the hole of `issues/fixed/2026-12-05-an-inherited-trait-contract-is-not-asserted-at-run-time.md` by another spelling.

It is E0633 at the `impl`'s member, for a concrete and for a generic `impl`, in every mode. The help names both repairs:

- write the member as a function literal in the `impl`. A literal that declares no clause inherits the trait member's contract: its entry and every `return` assert it, and its own verify task proves its body against it;
- declare the clause on the named function. Its own contract is asserted, and the variance obligations check it against the trait's.

A named function that declares the clause itself stays accepted (`tests/spec/fixtures/valid/trait-variance.yo` is that shape).

With the reject nothing plants a trait's clauses on a clause-less function any more: `register_impl_inheritance_task` and the synthetic `impl-inherits@…` task are deleted, with the contract-table hook that only the planting wrote through. A literal that declares no clause carries the inherited contract itself (`inherited_contract_for`).

Tests: `tests/contracts-inherited.test.yo` (the rejected shape for a concrete and a generic `impl`, and a named function that declares the clause), the cli-case `tests/cli-cases/a-contracted-trait-member-bound-to-a-clause-less-named-function-is-e0633` (the diagnostic and its help), and the registry's example pair for E0633.
