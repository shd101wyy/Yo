# An array constant in an `Array(T, 2)` slot keeps its `i32` elements when another argument fixes `T`: 301 is read as the `u8` 45

**Severity:** S1 — a program that type-checks computes a wrong value, with no Yo diagnostic.

- Filed: 2026-12-25, found by rule V4 of the lowered bodies' validator (`src/yir/validate.yo`) over `tests/comptime-slots.test.yo`.
- Affects: develop `ca5ff5db39` (run). Fixed the same day (v0.2.94), by the fix of
  [`2026-12-25-a-parameter-built-over-a-type-variable-accepts-an-argument-of-any-type`](2026-12-25-a-parameter-built-over-a-type-variable-accepts-an-argument-of-any-type.md).

## Reproducer

[`issues/repros/2026-12-25-an-array-constant-in-a-generic-array-slot-keeps-its-i32-elements-when-another-argument-fixes-t.yo`](../repros/2026-12-25-an-array-constant-in-a-generic-array-slot-keeps-its-i32-elements-when-another-argument-fixes-t.yo):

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

It compiled with rc 0 and printed `45`; it is E1102 at `K` now. With `plain :: (fn(x : Array(u8, 2)) -> (r : u8))(x(usize(1)))`, `plain(K)` is E1102: `the compile-time value 300 does not fit in u8 (0..=255)`.

The C of the call, for `K :: [250, 251]`, passes an array of the wrong element type:

```text
yo_id_..._u8_id_u8_rtparam0_Array_comptime_int__2__rtparam1_u8_ret_...((Array_int32_t_2)((Array_int32_t_2){ .data = { 250, 251 } }), (uint8_t)(3));
```

## Root cause

The argument was read before anything bound `T`, so the slot rule of
[`2026-12-22-an-array-constant-of-untyped-integers-keeps-its-i32-elements-in-a-typed-array-slot.md`](2026-12-22-an-array-constant-of-untyped-integers-keeps-its-i32-elements-in-a-typed-array-slot.md)
had no element type to apply. After `T` was bound, the argument check of `src/evaluator/calls/function.yo` left out a
parameter whose declared type holds a type variable, so nothing compared `Array(comptime_int, 2)` with `Array(u8, 2)`: the
instance was keyed with the first and the emitter lowered its elements as `int32_t`.

## Fix

`_fv_check_arguments` applies the slot rule (`adopt_comptime_slot_type`) at the solved type, before the instance is keyed: an
element that does not fit is E1102, and `K :: [250, 251]` makes an instance over `Array(u8, 2)`.
`_check_arguments_at_solved_types` does the same for a method.

## The family

Each constant was tried with `T` fixed by a later and by an earlier argument, as a function and as a method, beside the same
function with `u8` written for `T`:

| The slot | Out of range, before | Now |
| --- | --- | --- |
| `Array(T, 2)`, `Array(Array(T, 2), 2)`, `&Array(T, 2)` | ran, `45` | E1102 |
| `Tuple(Array(T, 2), bool)` | ran, `45` | E0601, as with `u8` written: a tuple constant is not converted |
| `Array(T, 2)` at `T := f32` | E1102 | E1102 |
| `Option(Array(T, 2))`, a record over `T` | refused | refused |

A constant that fits is accepted wherever the written-out function accepts it, except the forms listed in
`issues/2026-12-25-an-argument-that-takes-its-type-from-its-parameter-is-not-solved-by-the-other-arguments.md`.

## Test

`tests/comptime-slots.test.yo`, "an array constant beside an argument that fixes its element type".
