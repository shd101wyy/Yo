# The coroutine step-clause splice raises the evaluator's allocation count for every function

**Severity:** S3: a performance regression. Nothing is miscompiled and no diagnostic changes. On unchanged source, the v0.2.89 compiler's `check src/main.yo` makes 4.7% more allocation calls than v0.2.88's. **This blocks the v0.2.90 cut**: the `check_src_main_alloc_calls` baseline was re-recorded at the v0.2.89 cut for the tree's growth only (`scripts/bootstrap/memory-ratchet.tsv`, 2026-12-15).

## Measurement

The method is the ratchet job's, run on one Linux box: the stage-2 C rebuilt on glibc malloc, `alloc_count.so`, `setarch -R`, `check src/main.yo`. The box reproduces CI to +0.011%: develop `8f192757d` counts 6,434,015,926 here and 6,433,302,492 in CI run 49238817688.

| Binary \ tree | develop `8f192757d` | v0.2.89 union |
| --- | --- | --- |
| develop | 6,434,015,926 | 6,605,333,115 (final head `f06953731`) |
| union (`e6420a128`, rows 1-19) | **6,739,287,901 (+305.3M, +4.7%)** | 6,917,574,568 (final head) |

An earlier trial union of rows 1-16, without `g15b`, `coro3` and `ag0b`, read 6,514,104,781 binary and tree together. `ag0b` changes no `src/`. So the binary step comes from `g15b` (GENERATORS G15b) or `coro3` (COROUTINES C-3, CV-1a).

## Probable cause

This was found by reading the diff and has not been measured yet. `splice_yields_checks` (`src/evaluator/builtins/gen.yo`) is called from `try_to_implement_function_by_function_type` (`src/evaluator/calls/function-type.yo`) for every function with a body. In v0.2.88 it returned before doing any type work. coro3 computes the result's coroutine kind first:

```yo ignore
result_slot := _coro_slot(&Option(ExpectedTypeCtx).Some(ExpectedTypeCtx(ty : Rc.clone(result_ty.*), env : snapshot_env(env))));
on_coro := (result_slot.is_some() || (resolve_assoc_type_for_target(result_ty, &String.from("Item"), env).is_none() && resolve_assoc_type_for_target(result_ty, &String.from("Yield"), env).is_some()));
```

The early-out on `(clauses.len() == usize(0)) || in_erased_fn` comes only after that. So a function with no step clause still pays for an environment snapshot and up to two associated-type resolutions, each building a `String` key. `on_coro` is read only on the error path `_nested_clause_err`.

There are two smaller secondary suspects, each charged per call:

- `evaluate_try_match` (`src/evaluator/builtins/try.yo`) builds a `leave` closure and calls `coro_body_completes_checks()` for every `try`.
- `evaluate_assignment` tests `variable_name.starts_with(CORO_ARG_SNAPSHOT_PREFIX)` on every assignment.

## Fix direction

Compute the coroutine kind lazily, only where `_nested_clause_err` needs it and after the early-out. Keep the nested-clause check running for erased functions. To confirm the fix:

- The fixed binary checking the develop tree counts about 6,434M.
- An emit-diff of `src/main.yo` against the union binary is empty.
- Its PR re-records `check_src_main_alloc_calls` at its measured count.

## Test

The test is the ratchet itself: `scripts/bootstrap/eval_work_ratchet.sh`, CI's `Evaluator memory ratchet (work)` job. The v0.2.89 baseline leaves about 18M calls (0.27%) of headroom, so develop's ratchet goes red on the first v0.2.90 source growth until this is fixed.

## Fix

`splice_yields_checks` computes the result's coroutine kind (`_result_coro_slot`, `_result_is_coro`) only after its early return; the nested-clause error path computes it when it fires (gen.yo +15/−5). Attribution: an LD_PRELOAD backtrace sample of every 10007th allocation over `check src/main.yo` (develop tree): `splice_yields_checks` 0 → 313.6M inclusive, all through `resolve_assoc_type_for_target` (+312.3M) → `find_associated_type_from_generic_impls` (+303.0M); nothing else moved beyond noise. Fixed stage 2 (glibc malloc rebuild, eval_work_ratchet.sh's command) on the develop tree: 6,433,451,587 (develop binary 6,434,015,926; union binary 6,739,287,901). Emitted C of src/main.yo: identical to the unfixed compiler's up to the names of 159 generic type instances and declaration order (instantiation order moved). tests/coroutines.test.yo 57/57, tests/generators.test.yo 29/29. Enforced by scripts/bootstrap/eval_work_ratchet.sh (no unit test can see an allocation count).

Branch `perf/v89-eval-alloc`, commit `fde73258b` (on develop `828cc2c7d`, v0.2.89 published). Re-recorded baseline: the fixed stage 2 (the tree's stage 1 emits the stage-2 C, rebuilt on glibc malloc, `eval_work_ratchet.sh`) checking its own tree counts 6,607,299,767 allocation calls, so `check_src_main_alloc_calls` goes 6,605,333,115 → 6,607,299,767 (+0.03%; `scripts/bootstrap/memory-ratchet.tsv`, 2026-12-16). The old value was the tree cell only (the develop binary checking the union tree); the 2x2 predicted about 6,604.8M for the fixed binary, and the other +2.5M is the source merged since `f06953731`.
