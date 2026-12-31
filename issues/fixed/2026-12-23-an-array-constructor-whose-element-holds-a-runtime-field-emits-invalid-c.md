# An array constructor whose element holds a runtime field emits invalid C

**Severity:** S2 — a valid program passes `yo check` and does not compile. The literal `[a, b]` of the same elements
compiles, and so do elements bound to locals first.

- Filed: 2026-12-23 (found by a test program of the `v0293/slices` review; v0.2.92 has it).
- Status: fixed 2026-12-23 (branch `v0293/array-ctor-hole`).

## Reproducer

```yo
{ String } :: import("std/string");
{ println } :: import("std/fmt");
Item :: struct(name : String, n : i32);
mk :: (fn() -> Array(Item, 2))(
  Array(Item, 2)(Item(name : String.from("a"), n : i32(1)), Item(name : String.from("b"), n : i32(2)))
);
main :: (fn() -> unit)({
  xs := mk();
  println(&xs(usize(1)).name);
});
export(main);
```

```text
error: expected expression
  … { .data = { (__yo_t_…){ .__yo_v_name = /* skip generating value */, … } … } }
```

## Root cause

`issues/fixed/2026-10-20-an-array-or-tuple-literal-whose-element-holds-a-runtime-field-emits-invalid-c.md` is the same
hole in the literals: a struct or enum literal with a runtime field evaluates to a value whose field is an
`UnknownVal`. That fix made the array and the tuple literal ask `value_contains_unknown`. The constructor call
`Array(T, N)(…)` has its own copy of the question (`try_to_implement_array_by_array_type`,
`src/evaluator/calls/array-type.yo`), which still asked `is_unknown_val` of the element alone. The array got a
compile-time value, and the constant initializer has a hole where the runtime field belongs.

## Fix

The constructor asks `value_contains_unknown` too. Test: `tests/array.test.yo`, "An array constructor whose element holds
a runtime field builds it at run time".
