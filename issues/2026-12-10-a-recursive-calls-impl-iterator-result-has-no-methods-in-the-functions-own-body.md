# A recursive call's `Impl(Iterator)` result has no methods in the function's own body

**Severity:** S2 — a function returning `Impl(Iterator(Item := T))` cannot call a method on its own recursive call's result (E0610); it blocks every recursive generator, so GENERATORS G12's frame-cycle check (E0944) cannot be reached.

## Symptom

`issues/repros/recursive-call-impl-iterator-result-has-no-methods.yo` (no
generators; the G-1b tree's stage 1):

```yo ignore
nums :: (fn(n : i32) -> Impl(Iterator(Item := i32)))({
  c := cond((n <= i32(0)) => usize(0), true => nums(n - i32(1)).count());
  mut(xs) := ArrayList(i32).new();
  xs.push(i32(c));
  xs.into_iter()
});
```

```text
error[E0610]: No method "count" on Impl(Iterator): the type has no field or method with that name.
Receiver slot types probed: Impl(Iterator), &Impl(Iterator), &mut Impl(Iterator), &&Impl(Iterator).
  --> recimpl.yo:3:64
```

`for(nums(n - i32(1)), v => ...)` in the same body fails the same way
(`No method "into_iter" on Impl(Iterator)`). Outside the body, `nums(3).count()`
type-checks.

## Root cause (not yet traced)

Inside its own body the call's type is the function's declared result: a
`SomeT` named `Impl`, bounded by `Iterator(Item := i32)`, with no resolution
yet (the body is what resolves it). Method lookup on that `SomeT` finds
nothing: the lookup that reads a `SomeT`'s trait bounds serves a generic
parameter (`where(I <: Iterator(...))`), and a written `Impl` with no
resolution falls through. The printed type has also lost its `Item := i32`.

## Blocks

`tests/generators/corpus/` rows `gen-direct-recursion-unboxed`,
`gen-mutual-recursion-unboxed` (G12, E0944) and `gen-recursion-not-across-yield`
(G12's positive control), deferred in `scripts/generators-corpus.sh` to G-2,
whose boxed-recursion row needs the same fix. G12's detection
(`src/evaluator/builtins/gen.yo`, `_check_frame_cycle`) is in the tree and
unexercised until then. The E0944 registry entry's bad example stops at E0610 too:
`tests/internal/diagnostics-registry-examples.test.yo` exempts its bad half
(`_blocked_by_open_issue`), and the fix removes that exemption.

## Fix

Open. The regression test is the reproducer, which type-checks once fixed.
