# A `gen` body's borrow read only in a `yield`'s own operand is E0942

**Severity:** S3 — a valid program is rejected: G6 calls a borrow of the frame live across a `yield` when its last use is the `yield`'s own operand, which is evaluated before the body suspends. The repair is one line (`v := r.*; yield(v);`).

Found while probing review finding F1's liveness on `v0289/coro` at `824cfc4e3`; the released `yo 0.2.88` gives the same error, so this is develop's G-1, not C-1.

## Symptom

`tmp/fixme.yo`:

```yo
g :: (fn() -> Impl(Iterator(Item := i64)))(
  gen(() => {
    x := i64(1);
    r := &x;
    yield(r.*);
    yield(i64(2));
  })
);
```

```text
$ yo check tmp/fixme.yo      # yo 0.2.88
error[E0942]: `x` is borrowed across this `yield`: `r` borrows it and is used after the `yield`, and a suspended generator is a value that can move, so it cannot hold a borrow of its own local.
  --> tmp/fixme.yo:5:5
  |
5 |     yield(r.*);
  |     ^^^^^
```

## Root cause

`_check_live_across` (`src/evaluator/builtins/gen.yo`) asks `local_borrows_live_at(tok)` with the `yield`'s own token. `_lb_live_at` holds when the token lies between the borrow's start and its last use, and the last use, `r` in the operand, lies after the `yield` token, so the borrow counts as live across the suspension it precedes.

## Recommendation

Ask at the `yield` call's last token instead (the operand's end), as `_lb_live_past` does for a call's two-phase activation: a borrow whose last use is in the operand has ended there, and one used after the `yield` (or carried round a loop) still reaches past it. G2 keeps judging the item itself. It changes what `gen` bodies type-check, so it belongs to a G lane with GENERATORS' corpus re-run (`gen-` rows in `target` mode), not to C-1's review fixes; C-1's coroutine `yield`s at a reference resume type no longer reach this check (`issues/fixed/2026-12-14-a-borrow-a-coroutine-yield-returns-is-called-a-borrow-of-the-frame.md`).

## Fix

Fixed in v0.2.100. The refusal was the tree borrow checker's, which is deleted; the loan-facts pass accepts the program, and it runs clean under the address sanitizer.

Test: `tests/origins/accepted/a-gen-borrow-read-only-in-a-yields-own-operand-is-e0942.yo` (`scripts/origins-unsound.sh`).
