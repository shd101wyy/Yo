# A call that omits a defaulted argument of an uncontracted callee is `outside-subset` in `yo verify`

**Status:** FIXED 2026-12-07 (v0.2.86, `v0286/defaults-d0`).

**Severity:** S3 — no wrong verdict and no error: the caller's verification is reported as `outside-subset` ("logic function call arity mismatch"), so its coverage is lost silently for a call the language accepts.

**Found by:** the probes made for the design question
`issues/questions/2026-12-06-should-a-declaration-give-a-parameter-a-default-value.md`
(2026-12-07, `~/Workspace/Yo-wt/v0273/fable/default-params-probes/`). Re-run on 2026-12-07 with the tree binary of `integ/v0285-b3`.

## Reproducer

`tmp/fixme.yo`:

```yo ignore
pragma(Pragma.Verify);
half :: (fn(n : i32, (k : i32) ?= i32(3)) -> i32)(n);
c :: (fn() -> i32)(half(i32(10)));
```

## Observed

`yo verify tmp/fixme.yo` (`yo check` passes):

```text
  ok       fn@verify-omitted-default-outside-subset.yo:1 [verify] — no obligations
  n/a      fn@verify-omitted-default-outside-subset.yo:2 [verify] — no contracts; body outside the verifiable subset: call to a callee without contracts (not spec-transparent: its body is outside the verifier subset (logic function call arity mismatch (1 args, 2 params)))
verify: 1 ok, 0 assumed, 1 outside-subset, 0 unproven, 0 infeasible, 0 contradictory, 0 refuted, 0 solver-error, 0 subset-error (1 of the ok vacuous) — 0 queries, 0 cached, 0 folded, 0 probe queries (0 cached), 0 ms
```

## Root cause

The spec-transparent walk inlines a callee with no contracts as a logic function and compares
the call's written arguments with the callee's parameters (`src/verifier/vc.yo`, the two
`logic function call arity mismatch` checks, near lines 6926 and 7140). It does not fill an
omitted default with its declared value, so a call that leaves one out always has fewer
arguments than parameters.

## Next step

The spec-transparent walk fills omitted defaults (and binds labelled arguments by label)
before it compares the counts; the reproducer becomes a test in
`tests/spec/` whose caller is verified, not `outside-subset`. This is step D-0 of the question
doc's `## Ruling` (v0.2.86).

## Fix

Step D-0 of the ruling in
`issues/questions/2026-12-06-should-a-declaration-give-a-parameter-a-default-value.md`
(rule 3: an omitted argument is the call with the default written).

- Step 7 of `try_to_call_function_with_arguments` (`src/evaluator/calls/helper.yo`) records the
  default it evaluates for an omitted parameter, the node codegen emits, under the call node and
  the parameter's index (`record_call_default_arg`, `src/evaluator/builtins/contracts.yo`).
- A contract's call-site instance binds each parameter to `callsite_bound_arg`: the written
  argument without its label, else the recorded default (`_callsite_arg_type`).
- The verifier binds a call's arguments through `_call_bound_args` (`src/verifier/vc.yo`): labels
  stripped, recorded defaults appended. `_callee_call_term`, the spec-transparent and `logic`
  walks (`_logic_fn_app_term`, `_logic_fn_inline_term`) and `_call_written_names` use it.

## Verification

- `tests/spec/fixtures/valid/default-and-labelled-args.yo`: the reproducers. Before, `yo verify`
  fails it with the E0601 above; after, all five functions are `ok`.
- `tests/spec/fixtures/negative/default-arg-binds-declared-value.yo`: a default the requires
  rejects, and a transparent default that falsifies the caller's `ensures`, both refute, so the
  default is the declared value and not an unconstrained one.
- `tests/internal/verifier-negative.test.yo`, "a call binds a labelled argument and an omitted
  default as it does at run time", counts both (Z3-gated like its neighbours).
