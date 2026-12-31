# `derive` on a struct with a constant field is refused

**Severity:** S2 (a right program is refused). Only in the tree of v0.2.98; no release has it.

```yo
Tagged :: struct(tag :: i64(7), x : i32, y : i32);
derive(Tagged, Copy, Clone);
```

```text
error[E0605]: derive on "Tagged" failed: … Too many members provided. Expected 2 arguments, got 3.
```

## Cause

A field whose declaration gives its value takes no argument of a construction since `2026-12-31-a-construction-beside-a-constant-field-loses-a-default-or-an-argument.md`. The derived `clone` and `default`, and the shape forms `Type.map_fields`, `Type.build` and `Type.try_build`, still wrote an argument for every field of the type.

## Fix

`_derive_shape_of` (`src/evaluator/builtins/derive.yo`), which the seven derivations and the shape forms read, leaves out a constant of the type: it is no part of a value. A field keeps its place in the type's own list (`_DeriveField.at`), because `Default` and `Type.build` name its type by that index. So `Debug` and `Type.fold_fields` do not visit a constant either.

Test: `tests/struct-constant-field.test.yo`. It was found by `tests/size-of-declared-types.test.yo`.
