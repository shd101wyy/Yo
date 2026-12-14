# A coroutine argument moved in an arm that then returns is a false E0942

**Severity:** S2 — a valid program is rejected, and the repair the diagnostic suggests (`drop(first)` before the `yield`) is the program rejected.

**Status: FIXED** on `v0289/coro` (round 2 of the C-1 review fixes, 2026-12-14), before C-1 merged; verified on the round-2 stage 1 (`v89-coro-logs/r2-s1.yo`, built from `cc39cabc9`).

Found by the second reader of `v0289/coro` (`824cfc4e3..48d51b027`, finding F-D); confirmed on the round-1 stage 1 (`v89-coro-logs/fx-s1.yo`, built from `53a7db573`).

## Symptom

`tmp/fixme.yo` (`Watcher :: struct(w : &World)` with a `Drop` that reads `self.w.load`):

```yo ignore
watch :: (fn(done : bool) -> Impl(Coroutine(Watcher)(Yield := i64, Return := unit)))(
  coro({ done }(first : Watcher) => {
    cond(done => {
      drop(first);
      yield(i64(0));
      return(());
    }, true => ());
    ()
  })
);
```

```text
error[E0942]: `first` is live across this `yield`: it is the resume argument, which is lent for one resume, and it is used after the `yield` (its drop reads it: a value with drop glue is live until it is dropped or moved).
   --> tmp/rv2/fd1.yo:13:7
   |
13 |       yield(i64(0));
   |       ^^^^^
help: move it into the operand, or `drop(first)` before the `yield`
```

## Root cause

C16's walk takes the drops an exit runs from `_drops_at_exit` (`src/evaluator/builtins/gen.yo`), which treated a value as owned at the exit unless its `consumed_at_token` came before it. The flow log undoes an arm's move at the branch's join (`undone_moves`, `src/env.yo`), so `first` showed no move, and the `return` was taken to drop it after the `yield`. Codegen asks `variable_moved_at_cleanup_point` for exactly this case and emits no drop there.

## Fix

`_drops_at_exit` asks the predicate codegen's cleanup drops ask: a value is not dropped at an exit when it was moved before the exit's last token, by `consumed_at_token` or by a move the flow log undid inside the arm the exit sits in (`variable_moved_at_cleanup_point`, with the arm's own keep-drop counted as a drop, as codegen emits it). The exit's last token is `_m3_last_comparable_token_in_expr`'s, the evaluator's early-return pass's own.

## Tests

`tests/coroutines.test.yo`: `watch_once` (rejected before the fix) runs both paths in "a match binding, an arm's move before a return, and a yield statement in an arm", and its drops read each world while it lives (5 + 7; 5 on the path with no `yield`).
