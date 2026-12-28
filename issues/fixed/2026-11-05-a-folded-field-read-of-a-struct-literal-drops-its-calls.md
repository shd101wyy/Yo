# A folded field read of a struct literal drops the literal's calls

**Severity:** S2 — wrong output: a read of a compile-time-known field of a struct literal whose other fields are runtime calls is emitted as the constant, and the calls never run (their side effects are lost).

Found 2026-11-05 while fixing
`issues/fixed/2026-11-05-a-method-on-a-field-of-a-match-binding-over-an-inline-literal-emits-an-undeclared-identifier.md`.

## Reproducer

`issues/repros/2026-11-05-folded-struct-literal-field-read-drops-calls.yo`
(`yo compile <it> -o r && ./r` prints `1 2 calls=1`; expected `1 2 calls=2`):

```yo ignore
a := P(x : f(), y : i32(1)).y; // emitted as `int32_t a = 1;`: f() never runs
b := (f(), i32(2)).1;          // the tuple's call does run
```

## Root cause (as far as read)

The evaluator gives the field read the value `IntLit(1)` (the construction is a `StructVal` shell
whose `y` leaf is known), and the binding's initializer is emitted from that value, before
`_generate_field_access_raw` (`src/codegen/exprs/property_access.yo`) is reached. The tuple form
keeps its call, so the struct path folds where the tuple path does not. A read may be folded
only when its object has no runtime leaf (`value_contains_unknown`), as the field-access emitter
itself now requires; otherwise the read must evaluate the object.

## Rule

**A field of a literal is read without building the literal exactly when no part's expression has an effect, and no
part of the value owns something.**

- A part is **effect-free** when it is a literal, a name, a field read, a constructor, a tuple or a variant, a call of
  a compile-time function or of `size_of`, `align_of` or `type_of`, or an operator over compile-time values, each of
  effect-free parts. Everything else has an effect: a call, `runtime(..)`, an operator over a run-time value (it checks
  overflow), an index, a block, a branch.
- A value **owns something** when dropping it releases something: a cell, a `Drop`. A plain struct without `Copy`
  owns nothing, although its owner is tracked.
- In a compile-time evaluation nothing is built and nothing is dropped, so a known value is read.

## Fix (2026-12-28)

The fold was the evaluator's: the read carried the field's value, so the initializer, and any expression around the
read (`P(x : f(), y : i32(1)).y + i32(1)`), was emitted as a constant and the object was never built. The read has no
compile-time value now where the rule says the literal is built (`_read_must_build_its_object`,
`src/evaluator/exprs/property-access.yo`). The two halves are `literal_part_has_effect` and `value_owns_something`
(`src/evaluator/literal-read.yo`).

Earlier forms of the fix asked whether the value was known yet, and whether its type needs a drop. Both are true of
literals that run nothing, and array lengths in function bodies were rejected.

Tests: `tests/internal/literal-read.test.yo` (the two halves on each shape), `tests/temporary-field-read.test.yo`.
