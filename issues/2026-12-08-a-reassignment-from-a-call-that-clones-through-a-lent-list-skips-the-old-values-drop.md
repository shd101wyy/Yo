# A reassignment from a call that clones through a lent list skips the old value's drop

**Severity:** S2. The compiler leaks one argument list on every call whose arguments it evaluates out of source order. LeakSanitizer catches it, so `tests/internal/verifier-list-len.test.yo` fails. The same evaluator state could leak a user's local the same way, but no user-level program reproduces it yet.

Found 2026-12-08 by lane v86-p1p4 while gating STD_RUST_ALIGNMENT P-1 (the getters lend). Status: open. The P-1 PR works around it in `src/evaluator/calls/function.yo`, and the root cause is not isolated (see "What is not known").

## Reproducer

`issues/repros/2026-12-08-reassignment-skips-old-value-drop.yo` is the runtime-mode case of `tests/internal/verifier-list-len.test.yo` as a program. Compile it with the P-1 tree before the workaround, from the repo root:

```text
yo compile issues/repros/2026-12-08-reassignment-skips-old-value-drop.yo --std-path ./std --sanitize address -o r && ./r
```

```text
==1751605==ERROR: LeakSanitizer: detected memory leaks
Direct leak of 32 byte(s) in 1 object(s) allocated from:
    ... ArrayList(AstExpr).push  (std/collections/array-list.yo:401)
    ... _evaluate_function_call_unanchored  (src/evaluator/calls/function.yo: `runtime_arg_exprs.push(Rc.clone(evaled_arg))`)
SUMMARY: AddressSanitizer: 96 byte(s) leaked in 3 allocation(s).
```

The program was compiled with `-g --line-directives` to symbolize those frames. Before P-1, develop's battery ran the same test and it passed.

## What the emitted C shows

In `_evaluate_function_call_unanchored`, the funcval arm restores the arguments' source order after its argument loop:

```yo ignore
if(fv_reordered, {
  evaled_arg_infos = _fv_restore_order_infos(&evaled_arg_infos, &fv_eai_idx);
  runtime_arg_exprs = _fv_restore_order_exprs(&runtime_arg_exprs, &fv_rt_idx);
});
```

Both assignments save the old value into the assignment's temp ("Save old value by bytes"). The first assignment then drops that temp. With P-1's text of `_fv_restore_order_exprs`, the second one does not:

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

The assignment evaluator (`src/evaluator/exprs/assignment.yo`) makes no temp, and so no drop, when `lhs_consumed_by_rhs` is set. That flag is the target binding's `consumed_at_token`, read again after the right side is evaluated. So evaluating the call `_fv_restore_order_exprs(&runtime_arg_exprs, …)`, whose body consumes `list.get(bq)` with `.cloned()` (`self : Self`), leaves the caller's `runtime_arg_exprs` marked consumed. Later uses of `runtime_arg_exprs` (`pop`, the move into `set_runtime_arg_exprs_in_order`) are not reported as E0901, so the mark is not visible to them.

The callee's `.None` arm is `return(out)`, a sibling of the arm that calls `.cloned()`. That is the shape of `issues/2026-12-07-a-return-nested-in-a-cond-s-final-arm-leaks-the-local-a-sibling-arm-moved.md`. `_fv_restore_order_infos` has the same `.get(q).cloned()` read but no `return`, and its caller's old value is dropped.

## What is not known

- A standalone program with the same shape did not reproduce the leak: `restore(&exprs, &idx)` with the `return(out)` sibling arm, called from a `Result` function with `exprs = restore(&exprs, &idx)`. The trigger depends on something more in how the compiler's own call is evaluated, for example a def-time body check or a binding without `mut`.
- Which step sets `consumed_at_token` on the caller's binding.

## Fix direction

Find where consuming a lending getter's result inside a callee (`list.get(i).cloned()`, `list : &ArrayList(T)`) marks the argument's root binding consumed at the call site. Fixing that restores the old-value drop. Then put `list.get(bq).cloned()` back in `_fv_restore_order_exprs`. The test is `tests/internal/verifier-list-len.test.yo` under its default ASan run, which fails with that spelling today.
