# A struct and a type constructor's instance with the same fields share one specialization

**Status:** fixed (v0.2.93).
**Severity:** S1: a silent wrong answer. A generic function called with the second type runs the first type's code; with a run-time argument of the type the C does not compile.

Found 2026-12-23 by lane v92-default-instance-key. The published v0.2.91 emits the same invalid C.

## Reproducers

```yo
{ println } :: import("std/fmt");
P :: trait(r : (fn() -> usize));
A :: struct(a : u8);
impl(A, P(r : (fn() -> usize)(usize(3))));
C :: (fn(comptime(U) : Type) -> comptime(Type))(struct(a : U));
impl(generic(U : Type), C(U), P(r : (fn() -> usize)(usize(4))));
st :: (fn(comptime(T) : Type, where(T <: P)) -> usize)(T.r());
main :: (fn() -> unit)({
  println(`${st(A)} ${st(C(u8))}`);
});
export(main);
```

It prints `3 3`; `3 4` is right.

With a run-time parameter:

```yo
{ println } :: import("std/fmt");
A :: struct(a : u8);
C :: (fn(comptime(U) : Type) -> comptime(Type))(struct(a : U));
go :: (fn(generic(T : Type), p : &T) -> usize)(size_of(T));
main :: (fn() -> unit)({
  x := A(a : u8(1));
  y := C(u8)(a : u8(1));
  println(`${go(&x)} ${go(&y)}`);
});
export(main);
```

```text
error: passing '__yo_t_4862647444113238' to parameter of incompatible type '__yo_t_15196990924514592252'
```

## What decides it

- Two plain structs with the same fields are told apart (`D :: struct(a : u8)` beside `A` prints its own value).
- `C(u64)` beside `A`, or a field of another name, is told apart.
- The one specialization emitted carries `A`'s name in its key, also for the call with `C(u8)`.

- `newtype` is hit like `struct`. `Type.eq(A, C(u8))` is `true` for both.
- The pair as enums (`A :: enum(X(a : u8), Y)`) is refused, wrongly: `error[E0612]: Trait "P" is already
  implemented for type "A" ..., and this generic impl covers it too.`
- Two constructors with the same fields (`C(u8)` and `D(u8)`) are told apart, and so are `A` and an identity
  constructor's result.

## Root cause

The name of a specialization is precise (its signature holds `type_key`). The lookup before it is not:
`_find_specialization_cache` compares the type arguments with `are_types_compatible_exact`, and the struct arm of
that rule rejected two instances of different constructors and two declarations, but had no rule for an instance
(it has a `constructor_func_id`, its name is empty) against a named declaration (it has none). They fell through to
the comparison of the fields. The flow rule had the missing case already.

For enums the exact rule was right. The unification of an impl's receiver pattern `C(U)` with `A` accepted any two
enums with the same variant names, which is meant for two renditions of one declaration.

## Fix

- `are_types_compatible_exact` tells an instance from a named declaration (`_instance_and_declaration`, shared with
  the flow rule).
- The enum fallback of `synthesize_types` does not apply to two recorded declarations (`enum_decls_differ`).

Test: `tests/instance-and-declaration-identity.test.yo` (does not compile before the fix because of the enum pair;
each program above fails alone).
