# A reassignment from a call that clones through a lent list skips the old value's drop

**Severity:** S2. With P-1's text, the compiler drops nothing for the old list when it restores the argument order of a call. Each time that path runs, one argument list leaks. A user program with the same shape has not reproduced it.

**2026-12-31:** not reproduced; the report has no standalone program. `_fv_restore_order_exprs` is still in `src/evaluator/calls/function.yo`.

Found 2026-12-08 by lane v86-p1p4 while gating STD_RUST_ALIGNMENT P-1 (the getters lend). Status: open, worked around in the P-1 PR. The root cause is not isolated (see "What is not known").

## What the emitted C shows

In `_evaluate_function_call_unanchored` (`src/evaluator/calls/function.yo`), the funcval arm restores the arguments' source order after its argument loop:

```yo ignore
if(fv_reordered, {
  evaled_arg_infos = _fv_restore_order_infos(&evaled_arg_infos, &fv_eai_idx);
  runtime_arg_exprs = _fv_restore_order_exprs(&runtime_arg_exprs, &fv_rt_idx);
});
```

Each assignment saves the old value into the assignment's temp ("Save old value by bytes"). The first assignment then drops that temp. With P-1's text of `_fv_restore_order_exprs`, the second one does not:

```c
__yo_v_runtime_arg_exprs = _file____home_temp_177854234609089594610;
}   /* no drop of _file____home_temp_172455071765122936500, the saved old list */
```

One binary (a stage 1 of the P-1 tree) compiled `src/main.yo` from three trees:

| Tree | `_fv_restore_order_exprs` reads | Old value dropped |
| --- | --- | --- |
| develop (bfadf49ba) | `list.get_cloned(bq)` | yes |
| P-1 | `list.get(bq).cloned()` | **no** |
| P-1 with the workaround | `list(bq).clone()`, guarded by `bq < list.len()` | yes |

The assignment evaluator (`src/evaluator/exprs/assignment.yo`) makes no temp, and so no drop, when `lhs_consumed_by_rhs` is set. That flag is the target binding's `consumed_at_token`, read again after the right side is evaluated. So evaluating `_fv_restore_order_exprs(&runtime_arg_exprs, …)`, whose body consumes `list.get(bq)` with `.cloned()` (`self : Self`), leaves the caller's `runtime_arg_exprs` marked consumed. Later uses of `runtime_arg_exprs` (`pop`, the move into `set_runtime_arg_exprs_in_order`) are not reported as E0901, so the mark is not visible to them.

The callee's `.None` arm is `return(out)`, a sibling of the arm that calls `.cloned()`. That is the shape of `issues/fixed/2026-12-07-a-return-nested-in-a-cond-s-final-arm-leaks-the-local-a-sibling-arm-moved.md`, fixed on develop after this was found; whether that fix also restores this drop has not been checked.

## What is not known

- A standalone program with the same shape did not reproduce it: `restore(&exprs, &idx)` with the `return(out)` sibling arm, called from a `Result` function as `exprs = restore(&exprs, &idx)`.
- Which step sets `consumed_at_token` on the caller's binding.
- Whether a test runs this path: the leak `tests/internal/verifier-list-len.test.yo` showed under P-1 came from a different defect, `issues/fixed/2026-12-08-a-try-inside-a-return-skips-the-drop-of-a-local-its-call-lends.md`.

## Mitigation in the P-1 PR

`_fv_restore_order_exprs` and `_fv_restore_order_infos` read their lists in place (`idx(q)`, `list(q).clone()`).

## Fix direction

Find where consuming a lending getter's result inside a callee (`list.get(i).cloned()`, `list : &ArrayList(T)`) marks the argument's root binding consumed at the call site. Fixing that restores the old-value drop. Then put the getter reads back. The test is the emitted C of `src/main.yo`: the assignment `runtime_arg_exprs = …` must be followed by the drop of its saved old value.
