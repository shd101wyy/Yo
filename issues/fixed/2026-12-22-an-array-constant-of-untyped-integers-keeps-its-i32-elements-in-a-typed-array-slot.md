# An array constant of untyped integers keeps its `i32` elements in a typed array slot: `(x : Array(u8, 2)) = B` with `B :: [300, 301]` holds 300

**Severity:** S1 — a program that type-checks holds a value outside its element type, with no Yo diagnostic: a `u8` element prints 300.

- Filed: 2026-12-22 (lane `v92-comptime-int`, a probe of every slot a compile-time integer can reach). An old defect, present in v0.2.91; the lane does not change it.
- Status: fixed 2026-12-23 on `v0293/comptime-slots`.

## Fix

The cause above holds for a binding, an assignment and a field; the other slots never called `comptime_numeric_slot_type` (a parameter, a return, a `cond`/`match` arm, a nested element, an enum payload, a default value and a compile-time function's result each have their own path), and valid constants were broken there too: `f(B)` with `B :: [1, 2]` did not compile as C, and `(fn(comptime(n) : comptime_int) -> comptime(Array(u8, 2)))([n, n])` called with 300 gave 44. Every slot evaluates its value with the slot's type as the expected type, so the rule sits there once: `adopt_comptime_slot_type` (`src/evaluator/values/integer.yo`), applied by the raw evaluator, checks each element (E1102) and gives the constant the slot's type. `are_types_compatible` no longer lets an array of untyped elements flow into a typed one, so a slot that did not apply the rule would be a type error, never a wrong value.

Tests: `tests/comptime-slots.test.yo`.

## Symptom

The reproducer is [`issues/repros/2026-12-22-an-array-constant-of-untyped-integers-keeps-its-i32-elements-in-a-typed-array-slot.yo`](../repros/2026-12-22-an-array-constant-of-untyped-integers-keeps-its-i32-elements-in-a-typed-array-slot.yo):

```yo
{ println } :: import("std/fmt");
B :: [300, 301];
main :: (fn() -> unit)({
  (x : Array(u8, 2)) = B;
  println(`${x(usize(0))} ${x(usize(1))}`);
});
export(main);
```

Run on 2026-12-22 with a compiler built from `b5b18569a8` and the `std/` of `b7038e8747` (the v0.2.91 cut; the two commits differ in `src/` only in `exprs/assignment.yo` and the place-write origin audit of `evaluator/utils.yo`), it compiles with rc 0 and prints:

```text
300 301
```

The binding has the C type of the constant, not of its annotation:

```text
 Array_int32_t_2 __yo_v_x = (Array_int32_t_2){ .data = { 300, 301 } };
```

The same constant in other typed slots, on a stage 1 of `2551421864` (with `B :: [300, 300]`):

- as the argument of a parameter `a : Array(u8, 2)`, the C compiler rejects the program: `used type 'Array_uint8_t_2' where arithmetic or pointer type is required`;
- as the `Array(u8, 2)` field of a struct constructor, the element prints 44.

An array literal written in the slot, `(x : Array(u8, 2)) = [K, K]`, is a different path and is range-checked ([`issues/fixed/2026-12-22-an-array-literals-constant-element-is-not-range-checked.md`](2026-12-22-an-array-literals-constant-element-is-not-range-checked.md)).

## Root cause

`B` has the type `Array(comptime_int, 2)`, which `are_types_compatible` accepts at `Array(u8, 2)` element by element, as `comptime_int` is compatible with every integer type. The slot coercion (`comptime_numeric_slot_type`, `src/evaluator/values/integer.yo`) handles a bare `comptime_int` only, so the array value keeps its own element type, and codegen lowers `comptime_int` elements as `int32_t`. No step compares the elements with `u8` or retypes the constant.

## Fix shape

Coerce the constant where the slot is applied: when the slot is an array of a fixed-width integer or a float and the value is an `ArrayVal` whose elements are `comptime_int`, check each element (E1102) and give the expression the slot's array type, recursing for nested arrays. The binding, the assignment, the parameter and the field share `comptime_numeric_slot_type`, so the rule belongs there.

## Test

Rows in `tests/comptime-overflow.test.yo`: the reproducer is E1102; `B :: [1, 2]` in a `u8` array binding, parameter and field compiles, and `x` has the C type `Array_uint8_t_2`.
