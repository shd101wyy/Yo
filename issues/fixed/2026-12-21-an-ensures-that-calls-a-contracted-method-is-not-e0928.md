# An `ensures` that calls a contracted method with receiver syntax is not E0928

**Severity:** S2 — an invalid specification is accepted: a clause that calls a contracted method as `r.m()` passes `check`, while the same call written `T.m(&r)` is E0928, so the specification call rule depends on how the call is spelled.

- Filed: 2026-12-21, by lane `v92-k1` (PROOF_KERNEL K1). Its step-1 probes looked for the observers BigNat's contracts could call.
- Status: fixed 2026-12-22 by VERDICTS-129 item 5. The receiver-method path runs the one check (`check_spec_context_call`). The rule changed at the same time: a clause that runs may call a contracted function, in either spelling, so the reproducer is accepted by design. A clause that never runs, and a contract's call of its own function, are E0928 in either spelling (`tests/cli-cases/a-clause-that-never-runs-cannot-call-a-contracted-function`, rows 03 and 14).
- Before the fix: K1 does not fix it: K1 changes no file under `src/`, and its contracts avoid the shape (they call no contracted function).
- Owner: a lane that changes `src/` (the fix needs a stage-1 build and a negative fixture). The coordinator assigns it. The natural home is the next verifier or contracts lane, or the small `v92-bignat-hint` lane that K1's brief §10 already plans for v0.2.92.

## The rule

`.github/instructions/yo-syntax.instructions.md`, "Design-by-contract": "Erased code (clauses, ghost bindings, `logic` and `lemma` bodies, proof steps) never calls a function with a contract … (E0928)". The table above `check_spec_context_call` (`src/evaluator/builtins/contracts.yo`) states the same: a contracted fn is callable from exec code, and not from a specification unless the specification is a law's clause.

## Reproducer

[`issues/repros/2026-12-21-an-ensures-that-calls-a-contracted-method-is-not-e0928.yo`](../repros/2026-12-21-an-ensures-that-calls-a-contracted-method-is-not-e0928.yo):

```yo
{ ArrayList } :: import("std/collections/array-list");
W :: newtype(_v : ArrayList(u32));
impl(
  W,
  is_e : (fn(self : &Self, ensures(r == self._v.is_empty())) -> (r : bool))(self._v.is_empty())
);
mk :: (fn(ensures(r.is_e())) -> (r : W))(W(_v : ArrayList(u32).new()));
main :: (fn() -> unit)({
  w := mk();
});
export(main);
```

The same answer comes from the private v0.2.90 seed and from a stage 1 built from `8568f354d4` (src/ equal to develop `a29c73d542`):

```text
$ yo check issues/repros/2026-12-21-an-ensures-that-calls-a-contracted-method-is-not-e0928.yo --std-path ./std
  checked  fn@issues/repros/2026-12-21-an-ensures-that-calls-a-contracted-method-is-not-e0928.yo:11 [verify+] — its contract is asserted at run time; …
  checked  fn@issues/repros/2026-12-21-an-ensures-that-calls-a-contracted-method-is-not-e0928.yo:13 [verify+] — its contract is asserted at run time; …
rc=0
```

The same clause spelled through the type, `ensures(W.is_e(&r))`, is rejected:

```text
error[E0928]: '(W.is_e)' has a contract, so its body is not its meaning, and a specification cannot call it: the contract holds only for runs that return, and nothing runs a specification. Use a 'logic' function, or remove the contract; a law can state claims about '(W.is_e)'
   --> tmp/probe/e928q.yo:14:20
   |
14 | mk :: (fn(ensures(W.is_e(&r))) -> (r : W))(W(_v : ArrayList(u32).new()));
   |                    ^
rc=1
```

A contracted free function (`w_empty(&r)`) in the clause is rejected too. Only the receiver spelling gets through.

## Root cause

This is read from the source and confirmed by the two spellings above. The patch is the owner's to write and test.

- The specification call rules run in one place: `check_spec_context_call` (`src/evaluator/builtins/contracts.yo`).
- It is called only from the `.FuncVal` arm of the function-call evaluator (`src/evaluator/calls/function.yo`, the line `try(check_spec_context_call(&func_id_fv, ast_expr_id(&body_box), expr, ctx));`, ~14850 on develop `3c5a3cab12`). `W.is_e(&r)` and `w_empty(&r)` reach that arm.
- A receiver call `r.is_e()` is dispatched by the property-access method arm (`function.yo`, ~17518), which calls `try_to_call_function_with_arguments` (`src/evaluator/calls/helper.yo`). That path never calls `check_spec_context_call`, so the call is never judged against the rules.

The same gap should cover the other rows of the rule table when the callee is reached with receiver syntax: a `logic` method called from exec code, and a lemma called from a specification. A `logic` or `lemma` is rarely a method, but the fix should run the one check on both paths and not add a second copy of it.

## Fix direction

Call `check_spec_context_call` on the receiver-method path, with the resolved method's `func_id` and the user's call node. The clause's call ids are recorded by `_note_spliced_clause_calls` keyed on that node. A regression test is owed with the fix: a negative fixture beside `tests/spec/fixtures/negative/ensures-calls-contracted.yo` that spells the call as a method. It fails before the fix (the fixture is accepted) and passes after it (E0928).

## Effect on std

A clause in std that calls a contracted method compiles today and becomes E0928 after the fix. The fixing lane greps std and src for clauses that call a method whose definition carries `requires` or `ensures`, and rewrites them. `std/big-nat.yo` (K1) has none: its clauses call only `ArrayList.len` and `is_empty` (no contract) and the `Eq`/`Ord` trait operators (trait members carry none).
