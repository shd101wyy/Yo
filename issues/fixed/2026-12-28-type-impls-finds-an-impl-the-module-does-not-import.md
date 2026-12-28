# `Type.impls` finds an impl that the module does not import

**Severity:** S2: a compile-time answer depends on which file was evaluated first, without a diagnostic

**Status:** fixed for v0.2.97: an impl may no longer stand in a third module (E0642, `plans/reference/TRAIT_COHERENCE.md`, "Where an impl
stands"), so the program below is refused at `impl-c.yo`. Test: `tests/cli-cases/check-impl-in-a-third-module`. Found 2026-12-28 by the review of `plans/backlog/PROJECT_IMAGE.md`, and run again with the compiler of #2862.

## Reproducer

`trait-a.yo` declares the trait `Shown`, `type-b.yo` the type `Point`, `impl-c.yo` has `impl(Point, Shown(…))`
(as in `issues/fixed/2026-12-28-an-instance-made-in-another-module-hides-that-an-impl-is-not-imported.md`). `l.yo` imports all three.
`kd.yo` does not import the impl:

```yo ignore
{ Shown } :: import("./trait-a.yo");
{ Point } :: import("./type-b.yo");
kd_sees :: Type.impls(Point, Shown);
comptime_assert(kd_sees == false, "kd does not import the impl");
export(kd_sees);
```

| Checked | `kd_sees` |
| --- | --- |
| `kd.yo` alone | false |
| a program that imports `l.yo`, then `kd.yo` | **true**, so the assertion fails |

## Cause

`Type.impls` asks `type_implements_trait_bool` (`src/evaluator/builtins/type-fns.yo`), whose registry of impls
(`g_type_trait_registry`, `src/evaluator/trait-checking.yo`) says nothing about the module that holds the impl. A method call does ask
(`owner_visible_from_current`; registry: `YO_DESIGN.impl-visibility`).
