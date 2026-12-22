# A struct and a type constructor's instance with the same fields share one specialization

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

## Root cause

Not traced. The reuse of a specialization finds `A`'s for `C(u8)`, so its comparison of the type arguments is
structural where one side is an instance of a type constructor.
