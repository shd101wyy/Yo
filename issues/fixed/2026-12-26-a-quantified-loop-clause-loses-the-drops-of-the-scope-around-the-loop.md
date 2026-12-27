# A quantified loop clause loses the drops of the scope around the loop

**Severity:** S2 — a program that is right does not compile: the C drops a local after its scope has closed. In
one shape (the reproducer, built from this branch before the fix) the drop was lost and the value leaked.

**Status:** FIXED 2026-12-26 on `v0295/loop-invariant`. Regression test: `tests/loop-invariant-checks.test.yo`, "a
quantified clause leaves the scope around its loop as it was".

**Found:** 2026-12-26, when the invariants of a `for` began to be evaluated where they are checked:
`tests/spec/contracts-phase0.test.yo` stopped compiling. The `while` below fails under v0.2.93 too.

## Reproducer

```yo
{ ArrayList } :: import("std/collections/array-list");
{ assert } :: import("std/assert");
test("t", {
  mut(xs) := ArrayList(usize).new();
  xs.push(usize(1));
  (mut(m) : usize) = usize(0);
  while(m < usize(2), invariant(forall(q : usize, q >= usize(0))), {
    m = (m + usize(1));
  });
  assert(m == usize(2), "m");
});
```

`yo test` with v0.2.93:

```
error: use of undeclared identifier '__yo_v_xs'; did you mean '__yo_v_io'?
```

## Root cause

`_evaluate_quantifier` (`src/evaluator/builtins/contracts.yo`) pushes a frame for the binders, evaluates the body and
pops the frame. It then took over the environment recorded with the body, which was recorded before the pop and still
holds that frame, and answered it as the quantifier's own. The code after the loop went on in that environment, one
frame too deep, so the block around the loop found its locals in the wrong frame when it ended.

## Fix

The quantifier answers the environment it popped. Its body binds nothing outside.
