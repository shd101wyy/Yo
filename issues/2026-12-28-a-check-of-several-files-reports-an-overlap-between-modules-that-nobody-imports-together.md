# `yo check` of several files reports an overlap of two impls that no module imports together

**Severity:** S3 — `yo check a.yo b.yo` (or a directory) fails with E0612 at whichever file comes second, although each file alone passes and no program contains both.

Found 2026-12-28; the compiler before E0643 does the same.

## Reproducer

`tests/cli-cases/check-impl-in-a-third-module/fixture`: `first-half.yo` holds `impl(generic(T : Type), Pair(A, T), Shown(...))`
and `second-half.yo` `impl(generic(T : Type), Pair(T, B), Shown(...))`. Neither imports the other.

```
$ yo check first-half.yo second-half.yo
error[E0612]: Trait "Shown" is already implemented for type "Pair(A, B)" (first impl: first-half.yo:4:37), and this generic impl covers it too.
check: 1/2 file(s) passed
```

In the other order the error is in `first-half.yo`. Each file alone passes; `both-halves.yo`, which imports both, is
E0612 as it should be.

## Cause

One `yo check` evaluates all its files in one process, and `_check_generic_impl_coherence`
(`src/evaluator/values/impl.yo`) compares a new impl with every registered one, whether or not the module being
evaluated imports its module.

## Fix

Report the overlap at the first module whose import closure has both impls. That module is the one that can ask the
question (`plans/reference/TRAIT_COHERENCE.md`, "Where an impl stands").
