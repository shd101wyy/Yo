# A `derive` of an imported type below its use is not seen

**Severity:** S2: a valid program is refused, and the error names a derive that the program has.

**Status:** FIXED (v0.2.95). Released v0.2.94 has it.

## Reproducer

`p.yo`:

```yo
P :: struct(v : i32);
make :: (fn() -> P)(P(v : i32(1)));
export(P, make);
```

The main module:

```yo
{ P, make } :: import("./p.yo");
use :: (fn() -> i32)({
  p := make();
  q := p;
  p.v + q.v
});
derive(P, Copy, Clone);
export(use);
```

```
error[E0901]: use of moved value: `p`
help: `p` has type `P`, which is neither `Copy` nor `Clone`, so it is move-only: give the type `derive(P, Copy, Clone)` …
```

With the `derive` above `use`, or with `P` declared in the main module, it is accepted.

## Root cause

While `p.yo` was loaded, its own questions about `P` found the main module's pending `derive`, which cannot be evaluated before the import has bound `P`. It was passed over, and `P` was taken off the list of types with a pending `Copy`. The question in `use` then found none, and also read the remembered answer.

## Fix

A pending impl of an imported type that cannot be evaluated yet stays recorded, and an answer given meanwhile is not remembered (`_register_pending_answers`, `src/evaluator/context.yo`). It waits while an import or another binding above it is still to run, since it may be written with that name (`_stands_below_an_open_binding`).

Test: the CLI case `check-copy-derive-of-an-imported-type`. It was removed for v0.2.97, when a trait impl in a module that declares neither
the trait nor the type became an error (E0643, `tests/cli-cases/check-impl-in-a-third-module`): the program above is refused since.
