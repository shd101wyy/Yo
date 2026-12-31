# A field default over a type constructor's parameter is refused as a run-time call

**Severity:** S3: `(n : usize) ?= size_of(U)` in a type constructor's struct is refused, with a message that names the wrong reason.

Found 2026-12-23 by lane v93-self-in-field-default. The published v0.2.92 does the same.

## Reproducer

```yo
{ println } :: import("std/fmt");
H :: (fn(comptime(U) : Type) -> comptime(Type))(struct(x : U, (n : usize) ?= size_of(U)));
main :: (fn() -> unit)({
  h := H(u64)(x : u64(1));
  println(`${h.n}`);
});
export(main);
```

```
error: A ?= default must be a compile-time known value: size_of(U) is a runtime call. Write the field explicitly at each construction site instead.
```

`size_of(U)` is known in every instance. A default that names `Self` works, for example `?= Self.width()` with
`width : (fn() -> comptime(usize))(size_of(U))` in a generic `impl`.

## Root cause

The constructor's body is evaluated once with `U` open, where the default has no value yet, and `_evaluate_default`
(`src/evaluator/types/field.yo`) requires one. The default is evaluated again for each value that leaves the field out
(`instantiate_field_default`), so the first evaluation may accept an unknown value while a parameter is open, as the
second does for a type that still names one.
