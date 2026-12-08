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

Branch `v0286/fix-lambda-member-ensures`, rebased on develop `e02b4b9b1`. Stage 1 of the rebased head built
by the v0.2.85 seed (`nix develop … yo build --std-path ./std --cc clang`, rc 0). Z3 5.1.0. Logs under
`~/Workspace/Yo-wt/v86-bugs-logs/r-fix2/` (the same checks on `81e9bd694` with the v0.2.84 seed, all green,
under `fix2/`).

- The reproducer, `yo verify` with the stage 1: `refuted  fn@tmp/lam.yo:9:26`, `ensures#0: REFUTED (folded)`,
  rc 1 (develop: "no functions to verify", rc 0). The lambda on `i32`: refuted (`fn@…:9:28`). The
  full-signature twin: refuted as before (`fn@…:9`).
- `tests/spec/fixtures/negative/trait-inherit-lambda-false.yo`: the enum member and the `match` member are
  refuted (the `match`'s counter-example is `self = …B`); the struct member reports `subset` ("parameter
  outside the integer/bool/array subset"), exactly as its full-signature twin `impl(S, Flag(flag : (fn(self :
  Self) -> (r : i32))(i32(2))))` does. Develop reports nothing for all three.
- `tests/spec/fixtures/valid/trait-inherit-lambda.yo`: 2 ok, rc 0; `scripts/verify-both-modes.py --only
  trait-inherit-lambda.yo --only trait-inherit.yo`: 0 diverging (verify = verify+ = 3 proved).
- `yo verify ./std/spec` and `./std/collections` with the stage 1 and with develop: identical summaries (0;
  1 ok, 9 assumed, 3 outside-subset): no std member is an inheriting arrow function in a verified module.
- `tests/internal/verifier-trait-variance.test.yo` (`YO_TEST_Z3=1`, stage 1): 8 passed, the two new tests
  among them; `tests/internal/verifier-contract-splice.test.yo`: 2 passed.
- Stage 1 `yo check ./src --std-path ./std` 270/270; `yo check ./std --std-path ./std` 197/197;
  `yo compile src/main.yo --std-path ./std --skip-c-compiler` rc 0 (three pre-existing unused-variable
  warnings, none in a changed file). Seed (v0.2.85) `yo check ./src --std-path ./std`: 270/270.
- Language files with the stage 1 (`YO_TEST_Z3=1`), one call each: `contracts-inherited` 6 passed,
  `contracts-every-return` 13, `spec/contracts-phase0` 44, `spec/pragma-verify` 1.
- `yo fmt --check` (stage 1) on every changed file, `scripts/check-issue-refs.sh`,
  `scripts/check-embedded-yo.sh <stage 1>` (12 sites, 0 failures): rc 0.

Rebased again on develop `93580bdb9` (after E-5b and RM-2; one conflict, a cross-reference line in
`plans/backlog/RF2_USER_DERIVE.md` §9, kept both edits), and gated with a stage 1 of the `0635d07a0`
rebase merged with `v0286/fix-final-arm-return-leak` and `v0286/fix-literal-nested-runtime-field` (a
local merge, clean): `yo check ./src` 269/269, `./std` 197/197, `yo compile src/main.yo
--skip-c-compiler` rc 0, seed `yo check ./src` 269/269; the negative fixture 2 refuted + 1 subset-error
(rc 1), the valid fixture 2 ok (rc 0); `tests/internal/verifier-trait-variance.test.yo` 8 and
`verifier-contract-splice.test.yo` 2 passed (`YO_TEST_Z3=1`); `contracts-inherited` 6,
`contracts-every-return` 8, `spec/contracts-phase0` 44, `spec/pragma-verify` 1 passed; fmt, issue refs and
embedded programs (12 sites, 0 failures) clean.
