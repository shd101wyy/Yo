# A binding of an operator's result has no live range

**Severity:** S1 — `yo check` accepts a write to a place while the result of an operator that borrows it is live: a heap-use-after-free in safe code.

**Found:** 2026-12-22, by lane `v92-lookahead`, while replacing the look-ahead list of `issues/fixed/2026-12-21-a-binding-more-than-64-armed-statements-back-loses-its-look-ahead.md`. Reproduces with a develop stage 1 (`9b0d753442`'s checker).

## Reproducer

`tests/origins/unsound/operator-result-holder.yo`, in short:

```yo ignore
V :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(r : &(i32, p)));
impl(generic(p : Origin), V(p), Add(V(p))(Output : V(p), (+) : (fn(self : Self, other : Self) -> Self.Output)(self)));

a := V(ys)(r : ys.index(usize(0)));
b := V(ys)(r : ys.index(usize(0)));
c := (a + b);
grow(&mut ys);
println(c.r);
```

`yo check` exits 0, and under `--sanitize address` the program is a heap-use-after-free. `c := a.(+)(b);`, `mut(c) := (a + b);` and `(c : V(ys)) = (a + b);` are all E0911, as they should be.

## Root cause

A borrow's live range runs to the last use of its name in its block, which `local_borrow_range_of` read from a look-ahead frame. `evaluate_begin_expression` made that frame only for the statements `local_borrow_may_bind_projection_stmt` and three other predicates accepted, and that one refused a right-hand side that is an infix call other than `.`. Without a frame, `c`'s range ended at its own statement.

## Fix

The frames are gone: a binding's range is read from the statements of its block (`g_lb_blocks`, `_lb_block_stmt_of`), so every binding statement has one, whatever its right-hand side, and the predicates are deleted.

## Verification

`tests/origins/unsound/operator-result-holder.yo` is accepted before (develop `9b0d753442`'s checker) and E0911 after (stage 1 of `a38197ec4c`); its `-pos` twin compiles and runs clean under ASan. `check ./std` and `check ./src` with `--require-solver` rc=0 (no new E0911 in the tree); 35 borrow, origin, async and std test files rc=0; `origins-unsound.sh` 4 shards, 888 passed, 0 failed; `origins-corpus.sh today` and `generators-corpus.sh today` rc=0.
