# A `requires` naming a parameter the call omits or passes by label is a false E0601 under `Pragma.Verify`

**Status:** FIXED 2026-12-07 (v0.2.86, `v0286/defaults-d0`).

**Severity:** S2 — a correct call to a contracted function fails `yo check` (and `yo verify`) with a type error reported at the callee's contract, when the call leaves a defaulted parameter out or passes the named parameter by label; the positional call of the same function proves.

**Found by:** the probes made for the design question
`issues/questions/2026-12-06-should-a-declaration-give-a-parameter-a-default-value.md`
(2026-12-07, `~/Workspace/Yo-wt/v0273/fable/default-params-probes/`). Re-run on 2026-12-07 with
the tree binary of `integ/v0285-b3` (stage 1 of `5d650b5d6`); the probes gave the same
result on the v0.2.84 seed.

## Reproducer

Omitted default (`tmp/fixme.yo`):

```yo ignore
pragma(Pragma.Verify);
half :: (fn(n : i32, (k : i32) ?= i32(3), requires(k > i32(0))) -> i32)(n);
c :: (fn() -> i32)(half(i32(10)));
```

Labelled argument, no default involved:

```yo ignore
pragma(Pragma.Verify);
half :: (fn(n : i32, k : i32, requires(k > i32(0))) -> i32)(n);
c :: (fn() -> i32)(half(i32(10), k : i32(2)));
```

The control, `half(i32(10), i32(2))` with the first declaration, checks and proves
(`ok fn@...:2 [verify] — 1 obligation(s) proved`). Without `pragma(Pragma.Verify)` both files
check.

## Observed

`yo check tmp/fixme.yo`, omitted default:

```text
error[E0601]: Cannot unify incompatible types: "unit" and "i32"
  --> verify-requires-omitted-default-e0601.yo:2:56
  |
2 | half :: (fn(n : i32, (k : i32) ?= i32(3), requires(k > i32(0))) -> i32)(n);
  |                                                        ^^^
help: run `yo explain E0601` for more information
yo: error: check: 1 file(s) failed evaluator coverage
```

Labelled argument:

```text
error[E0601]: Cannot unify incompatible types: "unit" and "i32"
  --> verify-requires-labelled-arg-e0601.yo:2:44
  |
2 | half :: (fn(n : i32, k : i32, requires(k > i32(0))) -> i32)(n);
  |                                            ^^^
help: run `yo explain E0601` for more information
yo: error: check: 1 file(s) failed evaluator coverage
```

## Root cause

Under `Pragma.Verify` every call to a contracted function gets a call-site instance of its
contracts (`_stash_callsite_contracts`, `src/evaluator/builtins/contracts.yo`). It binds each
callee parameter to an unknown of the argument's call-site type, read by
`_callsite_param_type` → `_callsite_arg_type`, which takes the call's written argument at the
parameter's INDEX. An omitted default has no argument at that index, and the binder's fallback is
`t_unit()`; a labelled argument is not looked up by its label. So `k` is bound as `unit` and
`k > i32(0)` fails to unify. The arguments should be bound as the call binds them: by label, with
an omitted default's declared value filled in.

## Next step

Bind the call-site contract instance through the call's own argument binding (labels and
defaults), with both reproducers as tests in `tests/spec/` that fail before and pass after. It
is step D-0 of the question doc's `## Ruling` (v0.2.86), and it gates D-1, which adds places to
write a default (`extern` declarations).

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
