# What a `match` in a clause lends stays on the list for the rest of the run

**Severity:** S3
**Found:** 2026-12-30, in a profile of `yo check ./src`.
**Fixed:** 2026-12-30, with `tests/cli-cases/check-the-lends-of-a-match-in-a-clause-end-with-the-clause`.

```yo
{ ArrayList } :: import("std/collections/array-list");
first :: (fn(xs : &ArrayList(i32), ensures(match(xs.get(usize(0)), .Some(a) => (a.* == r), .None => (r == i32(0))))) -> (r : i32))(
  match(xs.get(usize(0)), .Some(a) => a.*, .None => i32(0))
);
```

`YO_DEBUG_N2B=1` prints `entries=1` at each access after this function, in every later function and module. There is
no wrong answer: an entry is live only at the positions of its own clause (`_lb_live_at`), so it refuses no right
program and hides no wrong one. It costs time. Each call and access of the rest of the run reads every entry, and the
share of that work in `yo check ./src` grew from 1 % at the start of the run to 20 % at its end.

## Cause

`evaluate_match` enters what an arm's pattern lends into the list of the live lends. The block around the `match`
takes them off again (`evaluate_begin_expression`). A clause (`requires`, `ensures`, `invariant`) is an expression in no
block, so nothing did.

## Fix

A `match` in a clause takes its own entries off when it ends.
