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

Not traced yet. The two lines come from `generate_pending_deferred_drops` (`src/codegen/exprs/return.yo`):
two pending entries name `s`. Read, not probed: one is likely the `.Some` arm's own drop of `s`, which the
evaluator schedules on an arm that keeps a value a sibling arm moves. The other is likely the loop body's
scope-end drop. `_pending_drops_to_emit` checks the emitted-once guard against drops emitted before the exit,
but nothing makes two entries for one target into one release.

It is not the first issue's duplicate entry. That issue's fix (`concat_pending_drops`, branch
`v0291/fix-sc-drop`) makes the pending list hold each drop expression once. A stage 1 built with that fix
(`8735b2fb5d`) still emits the reproducer's two drops, so the two entries are different drop expressions for
the same variable.

## Workaround in `src/`

`try_to_call_function_with_arguments` builds the omitted-default `ArgEntry` with
`arg_type : Rc.clone(ptype)`, so no arm moves `ptype`. That removes the shape from the compiler: the census
scan of the rewritten tree has no hit there.
