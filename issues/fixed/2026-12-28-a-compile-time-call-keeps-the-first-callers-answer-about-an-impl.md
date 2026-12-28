# A compile-time call keeps the first caller's answer about an impl

**Severity:** S2: a wrong compile-time answer without a diagnostic, in either direction, by the order of the imports

**Status:** fixed for v0.2.97: an impl may no longer stand in a third module (E0642, `plans/reference/TRAIT_COHERENCE.md`, "Where an impl
stands"), so the program below is refused at `impl-c.yo`. Test: `tests/cli-cases/check-impl-in-a-third-module`. Found 2026-12-28 by the review of `plans/backlog/PROJECT_IMAGE.md`, and run again with the compiler of #2862.

## Reproducer

The trait, the type and the impl stand in three modules
(as in `issues/fixed/2026-12-28-an-instance-made-in-another-module-hides-that-an-impl-is-not-imported.md`), and the trait's module has

```yo ignore
has_shown :: (fn(comptime(T) : Type) -> comptime(bool))(Type.impls(T, Shown));
```

`k.yo` asks `has_shown(Point)` and does not import the impl; `l.yo` asks the same and imports it.

| Checked | `k.yo` gets | `l.yo` gets |
| --- | --- | --- |
| each file alone | false | true |
| a program that imports `l.yo`, then `k.yo` | **true** | true |
| a program that imports `k.yo`, then `l.yo` | false | **false** |

The last row is the worse one: the file that does everything right gets the wrong answer.

## Cause

The memo of compile-time calls (`g_comptime_fn_caches`, `src/evaluator/calls/comptime-fn.yo`) is keyed by the function and its
arguments. What the body asks about impls depends on the module that asks, and the memo does not record it. Repairing
`issues/fixed/2026-12-28-type-impls-finds-an-impl-the-module-does-not-import.md` alone leaves this one.
