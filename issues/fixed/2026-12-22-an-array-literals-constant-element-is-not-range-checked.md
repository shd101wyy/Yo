# An array literal's constant element is not range-checked: `(a : Array(u8, 2)) = [K, K]` with `K :: 300` holds 44

**Severity:** S1 — a program that type-checks holds a wrong number, with no Yo diagnostic. The only sign is a C compiler warning (`-Wconstant-conversion`) in the build output.

- Filed: 2026-12-22 (lane `v92-comptime-int`, a probe of every slot a wide `comptime_int` can reach). An old defect of the 64-bit domain, present in v0.2.91.
- Status: fixed 2026-12-22 on `v0292/comptime-int`.

## Symptom

The reproducer is [`issues/repros/2026-12-22-an-array-literals-constant-element-is-not-range-checked.yo`](../repros/2026-12-22-an-array-literals-constant-element-is-not-range-checked.yo):

```yo
{ println } :: import("std/fmt");
K :: 300;
main :: (fn() -> unit)({
  (a : Array(u8, 2)) = [K, K];
  println(`${a(usize(0))} ${a(usize(1))}`);
});
export(main);
```

Run on 2026-12-22, printing the first element, with a compiler built from `b5b18569a8` and the `std/` of `b7038e8747` (the v0.2.91 cut; the two commits differ in `src/` only in `exprs/assignment.yo` and the place-write origin audit of `evaluator/utils.yo`, neither on this path). It compiles with rc 0 and prints:

```text
44
```

and the build output holds only C's warning:

```text
 2448 |   Array_uint8_t_2 __yo_v_a = (Array_uint8_t_2){ .data = { 300, 300 } };
```

The constructor form, `Array(u8, 2)(K, K)`, holds 44 the same way, and so does an array of untyped constants read at a run-time index: with `B :: [5000000000, 5000000000]`, `B(i)` is 705032704, because the array is emitted with `i32` elements.

A bare literal in the same place, `[300, 1]`, is rejected with E1102: the literal reads the element type as its context. A constant, or a folded expression, does not.

With an unbounded `comptime_int` ([`VERDICTS-126`](../../plans/verdicts/VERDICTS-126-comptime-int-unbounded.md)) a value wider than 64 bits reaches the same unchecked path: a `u64` element fails in the C compiler, and an `f64` element of `10^400` prints `inf`.

## Root cause

`evaluate_array_value` (`src/evaluator/values/array.yo`) takes the element type from the expected array type and accepts each element by `are_types_compatible`, under which a `comptime_int` is compatible with every integer and float type. Nothing compares the element's value with the element type, unlike a binding, an assignment, a field and a join. `try_to_implement_array_by_array_type` (`src/evaluator/calls/array-type.yo`) does the same for the constructor form, and the run-time index of `src/evaluator/calls/index-trait.yo` converts the element type `comptime_int` to `i32` without a look at the elements.

## Fix

The array literal and the constructor form check each element with `check_comptime_int_expr_fits` (`src/evaluator/values/integer.yo`) once the element type is known. A run-time index into an array of untyped constants checks every element against the element type the array is emitted with, because the index picks one at run time. Each is E1102.

A named array constant that enters a typed array slot whole is another path, fixed on 2026-12-23: [`issues/fixed/2026-12-22-an-array-constant-of-untyped-integers-keeps-its-i32-elements-in-a-typed-array-slot.md`](2026-12-22-an-array-constant-of-untyped-integers-keeps-its-i32-elements-in-a-typed-array-slot.md).

## Test

`tests/comptime-overflow.test.yo`: "an array or tuple literal checks each compile-time integer against its element type" and "a run-time index into an array of compile-time integers checks every element against i32".
