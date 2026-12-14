# A per-step clause's binder at a reference `R` is a reference to a reference where `yo verify` evaluates the predicate

**Severity:** S2 — `yo verify` (and every verify-target load) rejects each `coro` whose resume type is a reference and whose `accepts`, `yields` or `completes` clause reads through the argument; VERDICTS-118's `coro-fill-old-mut-arg` could not be loaded. `check`, `compile` and `test` are unaffected: outside a verify target the predicate is evaluated only where the splice puts it, in the body.

## Reproducer

`tests/generators/spec/coro-fill-old-mut-arg.yo` (`R = &mut ArrayList(u8)`):

```text
$ yo verify ./tests/generators/spec/coro-fill-old-mut-arg.yo --std-path ./std --format json
error[E0610]: No method "len" on &mut ArrayList(u8): the type has no field or method with that name.
Receiver slot types probed: &mut &mut ArrayList(u8), &&mut &mut ArrayList(u8), &mut &mut &mut ArrayList(u8), &mut ArrayList(u8), &&mut ArrayList(u8).
  --> ./tests/generators/spec/coro-fill-old-mut-arg.yo:7:35
  |
7 |     ensures(accepts(c, buf => (buf.len() < usize(4096))), yields(c, (buf, n) => (n == (old(buf.len()) + usize(1)))))
  |                                   ^
yo: error: verify: 1 file(s) failed evaluation
```

`tests/generators/spec/coro-clause-keeps-send.yo` (`R = &World`):

```text
error: check_if_function_parameter_matches_argument: arg has no ExprInfo
  --> ./tests/generators/spec/coro-clause-keeps-send.yo:7:45
  |
7 |   fn(limit : i64, ensures(accepts(c, w => (w.load >= i64(0))), yields(c, (w, over) => (over == (w.load > limit))))) -> (c : Impl(Coroutine(&World)(Yield := bool, Return := unit)))
```

(Both measured with the stage-1 binary of `af3b55683`.)

## Root cause

`evaluate_yields` (`src/evaluator/builtins/gen.yo`) binds each clause binder with its type from the coroutine's slot: `a : R`, `v : Yield`, `r : Return`. Commit `23c0f9946` made a binder whose type is a reference a reference binding, setting `variable_set_is_ref` / `variable_set_is_imm_borrow` as the function's own predicate does for a reference parameter (`src/evaluator/calls/function-type.yo`). But it kept the binder's type as the reference itself. Those setters re-derive the stored type (`_variable_resync_reference`, `src/env.yo`): a binding that becomes a reference binding stores `&pointee`, so `&mut ArrayList(u8)` became `&mut &mut ArrayList(u8)` and `&World` became `& &World`. A method read through the doubled reference found no receiver (E0610). The internal message `coro-clause-keeps-send` prints has a second cause, the spliced check's field read on a reference value ([its own doc](2026-12-14-a-clauses-field-read-on-a-reference-argument-is-an-internal-error.md)), which is reached in every mode.

The function's own clause binds `slot_pointee_at(param_types, i)`, the pointee, and lets the flag make it the reference.

## Fix

`evaluate_yields` binds a reference binder at its pointee (`t_slot_pointee`) and then sets the flags, as `function-type.yo` does. A binder whose type is not a reference is bound as before.

## Tests

- `tests/internal/verifier-assumed.test.yo`, "a per-step clause's reference binder reads the argument's referent (CV-1a, no solver needed)": loads both fixtures as verify targets and expects each function's `subset-error` naming CV-1b. `coro-fill-old-mut-arg` fails before this fix and passes after it (measured: `subset-error` with the stage 1 of `679ef41da`). `coro-clause-keeps-send` still failed after it, at the spliced check rather than at this binder: [the field read on a reference argument](2026-12-14-a-clauses-field-read-on-a-reference-argument-is-an-internal-error.md), fixed separately.
