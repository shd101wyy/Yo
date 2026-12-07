# A lambda impl member on an enum or struct receiver is never proved against the trait's `ensures`

**Severity:** S1: a violated contract passes `yo verify` silently. An impl
member written as a bare `self -> …` lambda on an enum or struct receiver gets
no `impl-inherits` task, so a body that breaks the trait's `ensures` gives no
report row and `yo verify` exits 0.

**Status: FIXED (2026-12-08)** by lane v86-bugs (branch `v0286/fix-lambda-member-ensures`): an
arrow-function member that inherits the trait's clauses gets its own verify task (`## Fix` below).

Found 2026-12-06 by the RF2_USER_DERIVE feasibility study (`plans/backlog/RF2_USER_DERIVE.md`
§9, probes `v5`, `v8`, `v10`, `v11`). Reproduced with the develop-built compiler
`yo-e3d-271e3ef99` and the tree's `std` at `7ec25b60e`, Z3 5.1.0.

## Reproducer

```yo
pragma(Pragma.Verify);

Flag :: trait(
  flag : (fn(self : Self, ensures((r == i32(0)) || (r == i32(1)))) -> (r : i32))
);

E :: enum(A, B);

// A bare `self -> …` lambda member: it inherits the trait's `ensures`, and 7 breaks it.
impl(E, Flag(flag : (self -> i32(7))));
```

```text
verify: target: tmp/rf2/lam.yo (1 .yo file(s), mode verify)
verify: no functions to verify (no verify/verify+ functions in the target set)
verify: 0 ok, 0 assumed, 0 outside-subset, 0 unproven, 0 infeasible, 0 contradictory, 0 refuted, 0 solver-error, 0 subset-error (0 of the ok vacuous) — 0 queries, 0 cached, 0 folded, 0 probe queries (0 cached), 0 ms
verify: harness OK
```

Exit code 0. The same member with a full signature,
`impl(E, Flag(flag : (fn(self : Self) -> (r : i32))(i32(7))))`, is refuted:

```text
  refuted  impl-inherits@tmp/rf2/full.yo:9:flag [verify]
    impl-inherits@tmp/rf2/full.yo:9:flag/ensures#0: REFUTED (folded)
```

The study measured the same silent pass with a `match` body (`v11`) and on a
struct receiver (`v8`), and a refutation for the lambda on an `i32` receiver
(`v6`).

## Cause

`register_impl_inheritance_task` (`src/evaluator/builtins/contracts.yo`)
returns early when the method's FuncVal already carries clauses
(`hook_func_requires`/`hook_func_ensures` non-empty), reading that as "the impl
declares its own contracts; variance governs". A lambda member gets the
trait's clauses copied onto it through its expected type's `origin_id`
(`anonymous-function.yo`), so it takes that early return. Its doc comment
records the gap: "The lambda shape gets piece 1 from origin_id but not piece 2
— no body task exists for lambdas". For the lambda on `i32` some other path
registers a body task; for an enum or struct receiver none does.

## Fix direction

Tell the copied clauses (the trait's own nodes) from clauses the member
declares, and register the `impl-inherits` body task for the former, as the
full-signature shape gets. The test is the reproducer above in `tests/spec/`
expecting `refuted`, plus the struct and `match` variants and a correct body
expecting `ok`. RF-2c (parked, `plans/verdicts/VERDICTS-99.md`) would generate
full-signature members, so it does not depend on this fix.

## Cause, after #2324

#2324 (LH-0b, merged 2026-12-07, after this was filed) deleted `register_impl_inheritance_task` and
its synthetic `impl-inherits` task: a member literal now carries the trait's clauses itself. A
`fn(...)` literal registers them under its own function type, and its own verify task (registered in
`src/evaluator/calls/function-type.yo`) proves its body against them. An arrow function (`self -> …`)
is evaluated by `evaluate_anonymous_function_implementation`
(`src/evaluator/values/anonymous-function.yo`), which splices the inherited clauses into its body as
run-time asserts and registers no verify task. So on develop `81e9bd694` the lambda member reported
nothing on every receiver, `i32` included (the study measured a refutation on `i32` before #2324);
the full-signature member is refuted as `fn@…:9`.

## Fix

`register_inherited_literal_verify_task` (`src/evaluator/builtins/contracts.yo`) registers the task a
`fn(...)` literal gets: the literal's unwrapped body, its parameters (bound as unknowns of their slot
types, reference parameters kept as references) and the inherited clauses in the literal's own
spelling (`inherited_contract_clauses`), each diagnostic-evaluated on fresh nodes, since the same
nodes are spliced into the body as asserts. Inert unless the module is a verification target in
`verify`/`verify+` mode. `evaluate_anonymous_function_implementation` calls it for an arrow function
(not a `=>` closure, which can capture) with inherited clauses, after the definition-time trial has
typed the body; a deferred (generic) body has no trial and no task, as before. The task id is
`fn@<file>:<row>:<column>`: the registry is first-wins on the id, and two members on one row are two
tasks. The literal's `ensures` asserts stay in every mode, because whether the body is deferred is
decided after the splice.

## Verification

VERIFICATION_PLACEHOLDER
