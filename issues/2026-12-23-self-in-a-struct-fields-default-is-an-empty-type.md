# `Self` in a struct field's default is an empty type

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

## Direction

`Self` in a field's default is the finished struct, each instance its own. A default needs a value at compile time and
its field's type, and neither the layout nor a field's type depends on it, so the defaults that name `Self` can be
evaluated after the type is complete. That is a second pass over the fields in `struct.yo` and `union.yo`, which also
has to update the registered fields (`register_struct_fields`) and the type instances already made from the shell. The
generic form fails for a reason of its own (the first row that says E1301) and needs its own look.
