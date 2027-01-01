# A copy written through a rebound reference in a loop is E0911

**Severity:** S2 — a valid program is rejected: `q.* = x.*` with a `u32` counts as storing a borrow of `x` in what `q`
points at, when `q` is bound again in the loop. A local for the value avoids it.

Found on 2027-01-01 by the generated loops of `scripts/proved-checks-fuzz.py` (class `Turns`). v0.2.98 and today's tree reject it.

```yo ignore
last :: (fn(x : &mut u32, n : u32) -> u32)({
  (mut(a) : u32) = u32(1);
  (mut(b) : u32) = u32(2);
  (mut(q) : &mut u32) = &mut a;
  (mut(i) : u32) = u32(0);
  while(i < n, i = (i + u32(1)), {
    if(i == u32(1), { q = &mut b; });
    x.* = i; // E0911
    q.* = x.*;
  });
  b
});
```

```
error[E0911]: Cannot write `x` here: `q` took what `b` held, which from the loop's second iteration on includes the `&` borrow of `x` the body stores into `b`; `q` is still live, and a `&` borrow freezes its place: while it is live, `x`, the places inside it and the places containing it are not written or moved.
```

With `v := x.*; q.* = v;` the program passes.

## Cause

Not traced. `b` is a `u32` and can hold no borrow, so the edge from `x` to `b` is wrong from the start: the assignment through
`q` seems to record the operand `x.*` as a reference before it is known to be read as a value.

## Direction

An assignment whose value's type holds no reference adds no borrow to its destination, in a loop too.

## Fix

Fixed in v0.2.100: the rule was the tree borrow checker's, which is deleted. The loan-facts pass reads the lowered body, where the stored value is a `u32` and no loan goes with it.

Test: `tests/local-borrows.test.yo`, "a copy written through a rebound reference in a loop".
