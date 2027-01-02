# A value assigned after a move is not dropped at a `return`

**Severity:** S2 — a right program passes `yo check` and ends in E1301 at `yo compile` (v0.2.99); v0.2.98 compiled it, and the value leaked.

**Fixed:** v0.2.100, with `tests/assigned-after-a-move.test.yo`. Found by the borrow reader.

## Reproducer

```yo ignore
mut(s) := String.from("first");
drop(s);
if(c, {
  s = String.from("second");
  return();
});
```

```text
error[E1301]: internal compiler error: there is no C for the function …: unlowered: a finding of rule V8
```

The same in an arm of a `match`, in a `while` body, with a `try`, and for a `break` or `continue` that leaves the block of `s`.
With a use of `s` after the assignment, or without the exit, it was right.

A second form, found by random programs (below), is a variable that is assigned again in a later operand of the call that takes its
value:

```yo ignore
take(s, {
  if(c, {
    s = String.from("second");
    drop(s);
    return();
  });
  1
});
```

Here the first value waits for the call, and nothing dropped it. Without the `return` and the `drop`, the end of the arm dropped the
value that waits, and the call took it again (E1301, rule V7).

## Root cause

- The evaluator gives an exit the drops of the variables that are moved on another path. It asked the source order of the last move and
  the exit (`_attach_if_cleanup_needs_drop`, `src/evaluator/exprs/begin.yo`). A variable that is moved first and assigned in an arm that
  leaves ends the block as moved before the arm, so the move came first and the exit got no drop.
- The YIR builder dropped the temporary that holds a waiting value where a list named the variable it came from: too seldom at an exit,
  and too often at the end of an arm.

## Fix

- The evaluation notes at each `return`, `break` and `continue` whether a variable with such a history holds a value
  (`ExitState`, `src/env.yo`), and the exit gets its drop where it does.
- An exit drops every waiting temporary of the scopes it leaves (`_settled_within`, `src/evaluator/yir-build/drops.yo`), and no other
  drop touches one.

The borrow checker now sees the drop: a holder that is assigned on such a path and borrows a value that dies first is E0911
(`tests/origins/unsound/a-holder-assigned-after-a-move-is-dropped-at-a-return.yo`).
