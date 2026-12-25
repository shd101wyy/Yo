# An array constant in an `Array(T, 2)` slot keeps its `i32` elements when another argument fixes `T`: 301 is read as the `u8` 45

**Severity:** S1 — a program that type-checks computes a wrong value, with no Yo diagnostic.

- Filed: 2026-12-25, found by rule V4 of the lowered bodies' validator (`src/yir/validate.yo`) over `tests/comptime-slots.test.yo`.
- Affects: develop `ca5ff5db39` (run). Status: open.

## Reproducer

[`issues/repros/2026-12-25-an-array-constant-in-a-generic-array-slot-keeps-its-i32-elements-when-another-argument-fixes-t.yo`](repros/2026-12-25-an-array-constant-in-a-generic-array-slot-keeps-its-i32-elements-when-another-argument-fixes-t.yo):

```yo
{ println } :: import("std/fmt");
K :: [300, 301];
second :: (fn(generic(T : Type), x : Array(T, 2), y : T, where(T <: Copy)) -> (r : T))(x(usize(1)));
main :: (fn() -> unit)({
  n := second(K, u8(3));
  println(`${n}`);
});
export(main);
```

It compiles with rc 0 and prints `45`. With `plain :: (fn(x : Array(u8, 2)) -> (r : u8))(x(usize(1)))`, `plain(K)` is E1102: `the compile-time value 300 does not fit in u8 (0..=255)`.

The C of the call, for `K :: [250, 251]`, passes an array of the wrong element type:

```text
yo_id_..._u8_id_u8_rtparam0_Array_comptime_int__2__rtparam1_u8_ret_...((Array_int32_t_2)((Array_int32_t_2){ .data = { 250, 251 } }), (uint8_t)(3));
```

## Root cause

Not traced to a line. The instance is made with `T := u8` and with its first parameter still typed `Array(comptime_int, 2)`, as its name says; the emitter lowers `comptime_int` elements as `int32_t`, and the result is cut to `u8` where the body returns. The parameter's type mentions `T`, which nothing has bound when the first argument is evaluated, so the slot rule of [`issues/fixed/2026-12-22-an-array-constant-of-untyped-integers-keeps-its-i32-elements-in-a-typed-array-slot.md`](fixed/2026-12-22-an-array-constant-of-untyped-integers-keeps-its-i32-elements-in-a-typed-array-slot.md) has no element type to apply. `tests/comptime-slots.test.yo:148` calls this very shape with `[1, 2]` and passes, since those values survive the cut.

## Fix shape

Once every argument has bound its variables, apply the slot rule again to an argument whose type still holds `comptime_int`: range-check the elements and give it the closed slot's type, before the instance is keyed.

## Test

In `tests/comptime-slots.test.yo`: the reproducer is E1102; `_take_beside(_OK, u8(7))` keeps its result, and `YO_YIR=all yo check` over the file refuses no body.
