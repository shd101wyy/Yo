# `Self` in a struct field's default is an empty type

**Status:** fixed (v0.2.93).
**Severity:** S1: a silent wrong answer. `(n : usize) ?= size_of(Self)` on a struct field is 1 for every struct.

Found 2026-12-23 by lane v93-self-in-default. The published v0.2.91 does the same.

## Reproducer

```yo
{ println } :: import("std/fmt");
H :: struct(x : u64, (n : usize) ?= size_of(Self));
main :: (fn() -> unit)({
  h := H(x : u64(1));
  println(`${h.n} ${size_of(H)}`);
});
export(main);
```

It prints `1 16`. Either `16 16` or an error is right.

| Field default `?= size_of(Self)` | Result |
| --- | --- |
| of a struct, named or positional; of a struct inside a struct | 1 |
| of a `newtype` | 1 |
| of a type constructor's struct, two instances | `error[E1301]`: `main` is not transpiled |
| of a `comptime` field | the C does not compile: `no member named '__yo_v_n'` |
| of an enum's payload | the payload's default is not used: E0603, "the field has no default value" |

`?= size_of(U)` in a type constructor's struct is refused ("size_of(U) is a runtime call"), so a default cannot depend
on the instance at all; `?= size_of(u32)` works.

## Root cause

A field's default is evaluated once, while the `struct(...)` expression is (`src/evaluator/types/field.yo`). `Self`
is a shell with no fields at that point, and `size_of` of the shell is 1. It does not depend on the call, unlike
[a parameter's default](fixed/2026-12-23-self-in-a-parameters-default-is-the-callers-type.md).

## Fix

A default that names `Self` is no longer evaluated at the declaration. Where a struct is built without the field, it is
evaluated for that struct (`instantiate_field_default`, `src/evaluator/types/field.yo`): `Self` is the finished type, each
instance its own, and every other name is read where the struct is declared. So a default may use `size_of(Self)`, an
associated function or constant, or a value of the struct. A default that needs its own value is E1110. A default with
the wrong type, or without a compile-time value, is reported where a struct is built, and is not reported for a struct
that nothing builds.

A default in a type constructor's struct that does not name `Self` is evaluated at the declaration, for its errors, and
again for each value: the E1301 in the table is gone.

The last three findings above are bugs of their own:
[a `comptime` field](../2026-12-23-a-comptime-struct-field-read-off-a-run-time-value-emits-invalid-c.md),
[an enum's payload](../2026-12-23-a-default-on-an-enum-payload-field-is-accepted-and-never-used.md) and
[`?= size_of(U)`](../2026-12-23-a-field-default-over-a-type-constructors-parameter-is-refused.md).

Tests: `tests/self-in-a-field-default.test.yo`, `tests/cli-cases/a-field-default-that-needs-itself-is-e1110`.
