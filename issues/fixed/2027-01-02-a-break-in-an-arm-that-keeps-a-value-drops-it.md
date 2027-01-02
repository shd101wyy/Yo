# A `break` in an arm that keeps a value which the other arm moves drops the value

**Severity:** S1 — v0.2.98 drops the value twice (a double free for one on the heap); v0.2.99 stops the program with E1301.

**Fixed:** v0.2.100, with `tests/assigned-after-a-move.test.yo`. Found by random programs that move, assign and leave.

## Reproducer

```yo ignore
mut(v) := make();
for(i32(0) .. i32(3), _i => {
  if(a, {
    if(b, {
      break;
    });
  }, {
    drop(v);
  });
  v = make();
});
use(&v);
```

```text
error[E1301]: internal compiler error: the borrow checker has no verdict on … (refused: V7, s49 uses _1.f0 on a path where _1 was moved out or dropped and not assigned again)
```

## Root cause

One arm moves `v`, so the arm that keeps it drops it at its end, where the arms meet. That drop is on the arm's list, and an exit in
the arm takes the lists of all the scopes that it leaves (`_scheduled_at_exit`, `src/evaluator/yir-build/drops.yo`). For a `return` that is
right. A `break` leaves the arm and not the block of `v`, and after the loop `v` holds its value.

## Fix

A `break` or a `continue` drops only what was made in the scopes that it leaves.
