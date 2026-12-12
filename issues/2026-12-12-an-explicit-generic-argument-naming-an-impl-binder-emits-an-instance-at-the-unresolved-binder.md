# An explicit `generic(T)` argument naming an impl's binder emits an instance at the unresolved binder, and the C compiler rejects it

**Severity:** S2. A correct program does not compile. Inside a method of a generic impl,
`impl(generic(T : Type), where(T <: Default), Box2(T), …)`, a call `mk(generic(T))` to a bounded generic
function emits an instance of `mk` at the unresolved `T`. Its body `F.default()` is spelled
`((void* (*)())void*.__yo_v_default)()`, which C rejects. The same call inside a generic function compiles
and runs. So does `mk(generic(i32))` in the impl, and a call that infers `F` from its expected type.

Found 2026-12-12 by the v0.2.89 lane `rf1b`. RF-1b's `Type.try_build` passes each field's type to its
helper as `generic(<field type>)` (VERDICTS-116 §3). Over a generic type in its own impl that type is the
impl's binder, so the form hits this bug there. `Type.build` lets the constructor infer `F` and does not.
It reproduces on a develop build at `8a5f6c08a` (the `v0289/rf1b` stage 1).

## Reproducer

`issues/repros/2026-12-12-an-explicit-generic-argument-naming-an-impl-binder-emits-an-instance-at-the-unresolved-binder.yo`:

```yo
{ println } :: import("std/fmt");
mk :: (fn(generic(F : Type), where(F <: Default)) -> F)(F.default());
_SBox :: (fn(comptime(T) : Type) -> comptime(Type))(struct(value : T, tag : i32));
impl(generic(T : Type), where(T <: Default), _SBox(T), Default(default : (fn() -> Self)(Self(mk(generic(T)), i32(4)))));
main :: (fn() -> unit)({
  b := _SBox(i32).default();
  println(&b.tag);
});
export(main);
```

`yo check` passes. `yo compile`:

```text
tmp/bd5.c:2484:66: error: expected expression
static inline void* yo_id_7517322487335802049000000_T____Default__id_5030_ret_5030() {
  void* _file____home_temp_3837146237280436041 = (((void* (*)())void*.__yo_v_default)());
```

| Call in the impl's method | Result |
| --- | --- |
| `mk(generic(T))` | the C error above |
| `default_field(generic(Type.get_struct_fields(Self).get(0).field_type), (), "value")` | the same C error |
| `mk(generic(i32))` | compiles |
| `Self(default_field((), "value"), …)`, where `F` is inferred from the field | compiles and runs |
| `mk(generic(T))` in a generic function `(fn(generic(T : Type), x : T, …) -> T)` | compiles and runs |

## Root cause (partial)

The emitted instance's key is `…_T____Default__…`: `mk` specialized at the impl's binder `T`, which still
carries only its bound. A generic function's body is checked at each call. A generic impl's method body
is also tried once at its definition (the generic-bounds trial). The explicit `generic(T)` argument
creates a specialization during that trial, and codegen then emits it. An inferred `F` creates none
there. Where the trial's specializations should be kept out of codegen has not been located.

## Test

When it is fixed: `Type.try_build` over `_SBox(T)` in its own impl, added to `tests/shape-forms.test.yo`.
It fails before the fix.
