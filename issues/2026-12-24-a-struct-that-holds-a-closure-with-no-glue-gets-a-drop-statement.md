# A struct that holds a closure with no drop glue gets a `drop` statement the emitter writes nothing for

**Severity:** S3 — a lowered body states a drop that does nothing; no program behaves differently, and the drop comparison reports the statement as a difference.

- Filed: 2026-12-24. Found by the first full drop comparison on a combined tree (the emitter's `YO_DROP_TRACE`
  against the body's `drop` statements, 474 programs of `tests/origins/unsound`): 2 of its 95 differences.

## Reproducer

`tests/origins/unsound/p4-1-generic-adapter-root-moved-pos.yo`, the local `it`:

```yo ignore
mut(it) := xs.iter().map({ &s }(x) => (x.* + s.len()));
// it : IterMap(I, B, F : (FnMut(A) -> B)): an iterator of references and a closure that captures `&s`
```

The second case is `Iterator.collect` (`std/prelude.yo`, `mut(iter) := self;`) at an instance whose `Self` is
such an adapter (`tests/origins/unsound/h1-param-receiver-caller-names-pos.yo`).

## What happens

Under `YO_YIR=dump:main` the body of `main` ends `it` with a statement:

```text
s57  drop(_4, scope)       [drop-scope]  …/p4-1-generic-adapter-root-moved-pos.yo:7:24
s58  storage_dead _4       [drop-scope]  …/p4-1-generic-adapter-root-moved-pos.yo:7:24
```

The C emitter writes nothing where `it` ends, so the comparison says:

```text
drop it@…:11:7 at …:7:24: a statement (scope), not emitted
```

## Root cause

`has_drop_glue` (`src/yir/place-type.yo`) is what rule V4 holds a `drop` statement to and what rule V8 asks a drop
for. It starts from `type_contains_rc_cell_or_move_only`, which is true of every closure typed `FnMut` (it is
move-only), and since `f0905b1fc1` it walks a capture record and answers by its captures. It does not walk a struct
of the program's that holds such a closure in a field: for `IterMap` it answers true, the evaluator's scheduled
drop is lowered, and V8 is content.

The emitter (`generate_drop_code_for_value`, `src/codegen/exprs/drop-dup.yo`) calls the type's drop glue when one
is registered (`get_dispose_function_for_type`) and then walks the fields, writing what each has; for `IterMap`
that is nothing.

## Why it is not fixed with a field walk

A walk of a struct's fields is right only for a struct with no drop glue of its own, and "has glue of its own" is
the emitter's registry of `__yo_drop_glue` methods, which holds the glue synthesized over a `Drop` impl and glue
for types with no user destructor. `src/yir/` may import `src/types/` alone, and the nearest answer there
(`_nominal_move_only_trait`, private) says "declares `Drop`", which is not the same set: it leaves out the cell
handles on purpose. An answer of "no glue" where the emitter has some makes rule V4 refuse a real drop, which is
worse than a statement that does nothing. The fix is one predicate that the emitter and `has_drop_glue` both read,
"a drop of this type writes something", owned by `src/types/` or handed to `src/yir/` as the evaluator hands
`MoveOnlyNominalFn`.

## Effect until then

A `drop` statement that drops nothing, in the body of any function that ends an adapter over an `FnMut`-typed
closure with no owning capture. The emitter that reads YIR writes nothing for it, as today's does. The loans pass
reads it as a shallow write of the place, like any drop without `uses-origins`.
