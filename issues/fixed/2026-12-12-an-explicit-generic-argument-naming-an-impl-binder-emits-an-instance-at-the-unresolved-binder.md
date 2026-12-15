# An explicit `generic(T)` argument naming an impl's binder emits an instance at the unresolved binder, and the C compiler rejects it

**Severity:** S2. A correct program does not compile. Inside a method of a generic impl,
`impl(generic(T : Type), where(T <: Default), Box2(T), …)`, a call `mk(generic(T))` to a bounded generic
function emits an instance of `mk` at the unresolved `T`. Its body `F.default()` is spelled
`((void* (*)())void*.__yo_v_default)()`, which C rejects. The same call inside a generic function compiles
and runs. So does `mk(generic(i32))` in the impl, and a call that infers `F` from its expected type.

Found 2026-12-12 by the v0.2.89 lane `rf1b`. RF-1b's `Type.try_build` passes each field's type to its
helper as `generic(<field type>)` (VERDICTS-116 §3). Over a generic type in its own impl that type is the
impl's binder, so the form hits this bug there. `Type.build` lowers the same way, and the lane had made it infer
`F` from the constructor to avoid this bug.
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

## Root cause

The emitted instance's key is `…_T____Default__…`: `mk` specialized at the impl's binder `T`, which still
carries only its bound. A generic impl's method body is evaluated once at its definition with `T` unresolved, and
the explicit `generic(T)` argument mints a specialization there. An inferred `F` mints none. Codegen skips a
function whose return type is generic (`should_skip_function_codegen`, `src/codegen/functions/declarations.yo`),
except a "plain `Impl(...)` existential": a top-level `SomeT` with a required trait (`_returns_plain_impl`). The
binder `T` with its `Default` bound has that shape, so the instance was kept and emitted. Its `T` has no C type
(`void*`).

## Fix

`_returns_plain_impl` holds only for an `Impl(...)` existential, the `SomeT` that `Impl(...)` builds (named
`Impl`, as `evaluate_impl_constraint` builds it). A bounded binder is not one, so an instance returning an
unresolved binder is skipped like any other generic return. A resolved `SomeT` was already not generic for
codegen.

## Test

`tests/shape-forms.test.yo`, "try_build over a generic type in its own impl": a `Take` impl for `_SBox(T)` whose
body is `Type.try_build(Self, c, take_field)`. The form passes `generic(<field type>)`, which is the binder `T`
for `value : T`. The batch fails to compile before the fix and passes after it. `Type.build` passes each field's
type the same way again (VERDICTS-116 §3), and "build is Default" covers it over `_SBox(T)`.
