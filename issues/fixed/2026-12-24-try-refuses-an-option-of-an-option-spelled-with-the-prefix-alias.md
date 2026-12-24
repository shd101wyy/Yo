# `try` refuses an `Option(Option(T))` that is spelled `??T`

**Severity:** S3 (a valid program is refused with a wrong message)

**Status: FIXED 2026-12-24** (v0.2.94, with the `??` operator, whose left side had the same reading).

## Reproducer

```yo
h :: (fn(o : ??i32) -> Option(i32))(try(o));
main :: (fn() -> unit)({
  _n := h(.None).is_some();
});
export(main);
```

```text
error[E0934]: `try(...)` takes a `Result(T, E)` or an `Option(T)`, and this operand is a `?(Option(i32))`.
```

Spelled `o : Option(Option(i32))`, the same program is accepted.

## Cause

`? :: Option` in the prelude is an alias, and an instantiation is named by the call that first made it. The first
`Option(Option(i32))` of this program is written `?(...)`, so the type renders as `?(Option(i32))`, and `try`'s
`_shape_of` (`src/evaluator/builtins/try.yo`) recognized the prelude's `Option` by the prefix `Option(` alone.

## Fix

`_shape_of` accepts the alias's name too. Test: `tests/try.test.yo`, "try on an Option of an Option spelled ??T".
