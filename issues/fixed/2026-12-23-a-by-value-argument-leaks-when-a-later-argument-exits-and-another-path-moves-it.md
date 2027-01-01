# A local passed by value leaks when a later argument of the call exits and another path moves the local

**Severity:** S2 — a leak on the error path of ordinary code; no use after free and no double drop.

- Filed: 2026-12-23, found by the lane `v0293/try-exit-drops-lent-local`, whose fix does not cover it.
- Affects: develop `1386e0a9a5` (run), v0.2.93's tree with that fix (run).
- **Status: FIXED** (v0.2.99), see [Fix](#fix).

## Reproducer

`Tok` has a `Drop`, `num` returns `Err` when `fail`, and `first` and `take` take a `Tok` by value.

```yo ignore
b :: (fn(early : bool, fail : bool) -> Result(i32, i32))({
  t := mk(i32(5));
  if(early, {
    r := first(t, try(num(fail)));
    return(.Ok(r));
  });
  .Ok(take(t))
});
```

`b(true, true)` drops no `Tok`; it should drop one. `t` moves when `first` runs, and the `try` leaves before that.

| Shape | Tokens dropped at the error exit |
| --- | --- |
| `r := first(t, try(num(fail)));` in an `if` that returns, `take(t)` after it (above) | 0 |
| the same in the operand: `return(.Ok(first(t, try(num(fail)))));` | 0 |
| no other path moves `t` | 1 |
| `first(...)` is the value of a `cond` arm, and the other arm moves `t` | 1 |
| the later argument assigns `t` again before it exits (below; run 2026-12-24 on v0.2.94's train) | 1 of 2 |

The last row has no other path that moves `t`; the first value is held for the call when the second one is stored:

```yo ignore
written_between :: (fn(fail : bool) -> Result(i32, i32))({
  mut(t) := mk(i32(5));
  .Ok(first(t, {
    t = mk(i32(6));
    try(num(fail))
  }))
});
```

`written_between(true)` makes two tokens and drops one; `written_between(false)` drops both.

## Root cause

An arm that leaves the function does not reach the later move, so the move it makes itself is recorded for the arm's
span only (`variable_undone_moves`, `src/env.yo`), at the position of the atom `t`. `_m3_attach_to_returns`
(`src/evaluator/exprs/begin.yo`) asks `variable_moved_at_cleanup_point` whether the local is already gone at the exit,
and that compares positions: `t` stands before the `try`, so it answers yes. The rule that a by-value argument moves
only when the call runs (`_m3_consumed_for_call_arg`) looks at the variable's last move, which here is the one after
the `if`.

## Fix

The walk that attaches the drops of an exit (`_m3_attach_to_returns`, `_m3_attach_to_loop_exits`) carries the moves an
exit is ordered against (`_PathMoves`): the last one, and those of the arms that leave. Inside an argument after the
one that moves the local it leaves out the move the call makes, whichever of the two it is.

The last row is the lowered form's: the first value waits in a temporary of the operand list (`Lower.settled`). An exit
now drops that temporary beside the value the local has been given since (`place_drop`,
`src/evaluator/yir-build/drops.yo`).

The printer that works from the tree (`YO_EMIT_VIA=tree`) decides a second time by position and still leaves these drops
out. It is not repaired: it goes with v0.2.99.

Tests: `tests/return-operand-exit-drops.test.yo`.

Related: `issues/fixed/2026-12-09-a-try-argument-leaks-when-a-later-argument-returns.md`, the same exit with a temporary.
