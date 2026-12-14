# A `&mut` reference binding yielded by a `match`/`cond` arm is not moved into the binding

**Severity:** S1 — `a := cond(c => m1, true => m2); a.* = v; m1.* = w;` is accepted, so two live `&mut`
references reach one place (VERDICTS-76 Q1 row 11's G-B program, `scripts/origins-unsound.sh`, goes red).

Found 2026-12-14 by a second reader of lane `v0289/armref` (head `4af8e4677`), confirmed by running it. The
lane's `ml_own` skip introduced the hole; develop (`v0.2.88`) has the opposite defect on the same line.

## Reproducer

`tests/origins/unsound/v76-mut-ref-move-cond-leaves.yo` (expects E0901):

```yo
pick :: (fn(m1 : &mut i32, m2 : &mut i32, c : bool) -> unit)({
  a := cond(c => m1, true => m2);
  a.* = i32(1);
  m1.* = i32(2);
});
main :: (fn() -> unit)({
  mut(x) := i32(1);
  mut(y) := i32(1);
  pick(&mut x, &mut y, true);
});
export(main);
```

On `4af8e4677` (`yo-arm-regate`): `check ... — evaluator OK`, rc 0. The discarded forms the lane added are
accepted the same way: `cond(c => h, true => bump(h)); h.n = i32(3);` and `h; h.n = i32(3);`.

On develop (seed `yo 0.2.88`) the positive program — the same without `m1.* = i32(2)` — is rejected:

```text
error[E0901]: use of moved value: `_file____home_temp_42381353038678911050`
  --> a1.yo:8:18
  |
8 |   a := cond(c => m1, true => m2);
  |                  ^^
```

## Root cause

`_bind_projection_result` (`src/evaluator/exprs/initialization-assignment.yo`) moves each leaf that is a `&mut`
reference binding with `set_expr_as_consumed(leaf)`, which consumes the variable the leaf's `ExprInfo` names
(`variable_name`). A leaf that is an arm's whole value is evaluated as a single-expression block that shares the
leaf's node id; that block clears `variable_name` and attaches its result temporary. So develop consumed the arm's
temporary (a second time: E0901 naming the temp), and the lane, seeing a name that is not the leaf's, skipped the
consume on the premise that the arm's own result transfer had moved the binding. It had not: the block's tail
transfer (`evaluate_begin_expression`) is gated on `are_types_compatible(variable_value_type(rv), ty)`, which
compares the pointee `i32` with `&mut i32`, so nothing consumed `m1`. A discarded statement's leaves, which the
lane reads as references, were never moved at all.

## Fix

Fixed 2026-12-14 on `v0289/armref`. A moved leaf consumes its OWN variable: the one the identifier read
resolved (`ExprInfo.source_variable`, which the shared block keeps), through the ordinary consume path
(`consume_reference_leaf`, `src/evaluator/utils.yo`), once per variable (`cond(c => h, true => h)` moves `h`
once). A discarded statement whose leaves read as references moves its `&mut` binding leaves the same way
(`consume_moved_chain_leaves`, called from `evaluate_begin_expression`), as Rust's does.

## Test

- `tests/origins/unsound/v76-mut-ref-move-cond-leaves.yo` (E0901 again) and the new positive control
  `tests/origins/unsound/v76-mut-ref-move-cond-leaves-pos.yo` (rejected by develop, accepted and run under ASan
  after): `scripts/origins-unsound.sh`.
- `tests/origins/reference-read-rule.test.yo`: `_rr_arm_moves`, `_rr_arm_moves_both`, `_rr_stmt_moves`,
  `_rr_bare_stmt_moves` (E0901 on the moved binding), `_rr_same_arms` (two arms, one move), and `_rr_statements`
  rewritten so `h` is read last.
