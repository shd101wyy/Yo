# A derived `Debug` of a generic type names the impl head's binder, not the instance

**Severity:** S2 (re-rated 2026-12-14 from S3). A builtin derivation returns a wrong value at run time, with a
workaround (write the `Debug` impl by hand): `issues/README.md` puts wrong runtime behavior with a workaround and
std APIs returning wrong values under S2, not with S3's cosmetics. `derive(generic(T : Type), where(T <: Debug), _DBox(T), Debug)`
renders `_DBox(i32)(value : i32(6), tag : i32(2))` as `_DBox(T)(6, 2)`. That is the type the impl was declared
over, with its binder `T`, not the instance `_DBox(i32)` that was printed. The fields are right.

Found 2026-12-12 by the v0.2.89 lane `rf1b` (`rf1bfix`), while adding `Debug` to RF-1b's acceptance battery
(`tests/shape-forms.test.yo`). It reproduces on a develop build at `76e77b0af` plus the `rf1bfix` changes.

## Reproducer

`issues/repros/2026-12-12-a-derived-debug-of-a-generic-type-names-the-binder-not-the-instance.yo`:

```yo
{ println, Debug } :: import("std/fmt");
_DBox :: (fn(comptime(T) : Type) -> comptime(Type))(struct(value : T, tag : i32));
derive(generic(T : Type), where(T <: Debug), _DBox(T), Debug);
main :: (fn() -> unit)({
  println(_DBox(i32)(value : i32(6), tag : i32(2)).debug_string());
});
export(main);
```

```text
_DBox(T)(6, 2)
```

## Root cause

`derive`'s `Debug` writes the type's name as a string literal into the generated body:
`_derive_debug_members(shape, type_to_string(target_type))` (`src/evaluator/builtins/derive.yo`). For a generic
derivation, `target_type` is the impl head `_DBox(T)`, so every instance prints the binder. The name has to come
from the instance, either rendered when each instance is specialized or written without its type arguments. Which
spelling `Debug` should use for a generic type (`_DBox(i32)(6, 2)` or `_DBox(6, 2)`) is not ruled anywhere.

## Test

When it is fixed: in `tests/shape-forms.test.yo`, "a fold into a formatter is Debug" compares the derived
`_DBox(i32)` text in full. Today it checks only the fields' suffix `(6, 2)`.

## Fix

Fixed in v0.2.90 (lane `diag`). This was run-time output, not a diagnostic text. `derive`'s `Debug` writes the type's name without its argument list (`_derive_debug_type_name` in `src/evaluator/builtins/derive.yo`): `_DBox(i32)(value : i32(6), tag : i32(2))` renders `_DBox(6, 2)`. That is the spelling the hand-written fold `Debug` of `_SBox` already has in `tests/shape-forms.test.yo`, and the only one one generated body can write for every instance: the body is generated once for the impl head, and nothing in a body can name the instance's type arguments (no comptime type-name facility exists). `docs/*/DERIVE_TRAITS.md` states the rule.

Test: `tests/shape-forms.test.yo`, "a fold into a formatter is Debug", compares `_DBox(6, 2)` and `_DBox(true, 2)` in full.
