# An early return in a match arm that keeps a value a sibling arm moves drops it twice

**Severity:** S1. A valid program frees memory twice. In a loop body, a `match` has one arm that moves a local
(`.None => _eat(s)`) and another arm that keeps the local and leaves early through `try` (`.Some(v) => { r :=
try(_g(v)); … }`). The `match` sits in a block that ends in `continue`. The early return's cleanup drops `s`
twice. With an `Rc` local, the second decrement frees the cell, and the next read of it is a use after free.

**Found:** 2026-12-21, by lane `v91-fix-sc-drop`, in the H3 census
(issues/fixed/2026-12-21-a-run-time-ensures-drops-the-temporaries-of-a-short-circuit-right-operand-twice.md). The
census scans the v0.2.90 seed's C for `src/main.yo` for a variable dropped twice on one straight-line path.
This was its one hit that is not a contract clause: `try_to_call_function_with_arguments`
(`src/evaluator/calls/helper.yo`) dropped `ptype` (a `TypeValue`) twice before the `try` that evaluates an
omitted parameter's default. That path runs only when that evaluation fails.

## Reproducer

`issues/repros/2026-12-21-an-early-return-in-a-match-arm-that-keeps-a-value-a-sibling-arm-moves-drops-it-twice.yo`:

```text
$ yo compile issues/repros/2026-12-21-an-early-return-in-a-match-arm-that-keeps-a-value-a-sibling-arm-moves-drops-it-twice.yo --sanitize address -o r && ./r
==1442217==ERROR: AddressSanitizer: heap-use-after-free on address 0x7c1ff65e0030 at pc 0x5555556d7965 bp 0x7bfff3ffe970 sp 0x7bfff3ffe968
```

The emitted C of the `.Some` arm's error path (v0.2.90 seed):

```c
            // Drop local variables before early return
yo_id_4683339436075136311000002(&(__yo_v_s));
yo_id_4683339436075136311000002(&(__yo_v_s));
            return _file____home_temp_67597922960403482772;
```

With a `String` local the same C runs clean under ASan, because the `String` drop glue survives a second call.
With an `Rc` local it does not. The same shape without the loop and the `continue` (the arm returns, and the
`match` is the function body's statement) emits one drop.

## Root cause

`_drop_in_arms_that_keep` (`src/evaluator/utils.yo`) handles a value that one arm moves and another keeps.
It appends `__yo_drop(s)` to each keeping arm's deferred drops (`mark_arm_keep_drop`). That drop rides
codegen's pending list while the arm is generated, so an exit inside the arm releases `s` through it. The
evaluator records the arm as an `UndoneMove` window with `arm_drop: true`, and its early-return pass reads
that window and adds no second drop. Codegen's exit flushes did not read it.

Usually nothing else is pending: the join marks `s` consumed, so its scope schedules no drop. Here the `if`
around the `match` ends in `continue`. Its moves are undone for the code after it, which reads `s`, so the
loop body's scope-end drop of `s` is scheduled and pending as well. At the `try`'s return inside the `.Some`
arm, `_keep_pending_drop` (`src/codegen/exprs/return.yo`) asked `_variable_moved_before_cleanup_point`
whether `s` was gone. `variable_moved_at_cleanup_point` skipped `arm_drop` windows, and the join's
`consumed_at_token` lies after the return. So both drops were emitted.

A `continue` or `break` inside the keeping arm does the same through `_emit_loop_body_drops_before_exit`
(`src/codegen/exprs/atom.yo`).

The fix of the first issue does not cover this one. That fix (`concat_pending_drops`) makes the pending list
hold each drop expression once, but the two entries here are different drop expressions for the same
variable. A stage 1 with that fix still emits both.

## Fix

At an exit inside a keeping arm, the arm's window counts as a move for every drop of the value except the
arm's own:

- `_variable_moved_before_cleanup_point` (`src/codegen/exprs/return.yo`) passes `include_arm_drops` as
  `!arm_keep_drop`.
- The loop-exit check in `src/codegen/exprs/atom.yo` passes `!is_arm_keep_drop(drop)`.

The arm's own drop still releases the value there, once. The `UndoneMove.arm_drop` doc (`src/env.yo`) says
codegen reads the window too.

## Verification

- `tests/try-in-a-cond-arm-drop.test.yo` gains two tests, `_arm_loop_try` (the reproducer's shape, leaving
  through `try`) and `_arm_loop_continue` (leaving through `continue`). Each counts `Drop`s of an `_ArmTok`.
  The v0.2.90 seed emits two drops for each shape (the census detector flags both), and the binary aborts in
  glibc (`tcache_thread_shutdown(): unaligned tcache chunk detected`). Under the seed both tests fail: `yo test`
  reports 9 passed and 2 failed. With the stage 1 of this fix the file passes 11/11.
- The reproducer and a probe of both shapes, built with the stage 1 under `--sanitize address`, run clean.
  The probe counts 2, 3, 3 and 3 `Drop`s, the exact values.
- The census detector over the stage 1's C of `src/main.yo`: 0 hits.

## Workaround in `src/` (kept)

`try_to_call_function_with_arguments` builds the omitted-default `ArgEntry` with
`arg_type : Rc.clone(ptype)`, so no arm moves `ptype`. That removes the shape from the compiler: the census
scan of the rewritten tree has no hit there.
The clone stays until `SEED_VERSION` carries this fix, because the stage 1 that runs this code is emitted by
the seed. That follow-up is parked in `plans/backlog/SEED_VERSION_AUTOMATION.md`.
