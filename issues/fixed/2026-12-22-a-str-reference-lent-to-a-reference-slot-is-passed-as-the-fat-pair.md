# A `&str` lent to a `&T` slot is passed as the fat pair, not as its address

**Severity:** S2 — `println(&a(1))` over an `Array(&str, 2)` passes `yo check` and fails in the C compiler.

**Found:** 2026-12-22, by the fix of `issues/fixed/2026-12-22-a-str-projection-in-an-untyped-literal-loses-its-borrow.md`, which types `[s.as_str(), …]` as that array. Both reproduce on develop (`3a4b8df9ab`), the array on v0.2.91 too.

## Reproducer

```yo ignore
s := String.from("hey");
(a : Array(&str, usize(2))) = [s.as_str(), s.as_str()];
println(&a(usize(1)));
```

```text
error: operand of type '__yo_str' where arithmetic or pointer type is required
```

The same error at the call for `H :: struct(r : &str, n : i32);` with `r := h.r; println(r);` or `(r : &str) = h.r; println(r);`. Those two have a second error inside `println`'s instance, which this fix leaves: `issues/fixed/2026-12-23-a-str-reference-name-at-a-generic-reference-slot-emits-an-instance-that-takes-a-pointer.md`. The same error too for an array nested in an array, and for an array field of a struct. `println(h.r)`, `&t.0` of a tuple, `&h.r` of a struct and `&xs(i)` of an `ArrayList` compile.

## Root cause

`println(v : &T)` is instantiated at `T := &str`, so its slot is a `&&str`, in C a pointer to the fat pair. `_apply_ref_amp` (`src/codegen/exprs/other-fn-call.yo`) passes an argument whose type is a reference to an unsized pointee as the pair itself, unless the evaluator recorded it as a place of reference type (`is_reference_self_place`). A written `&name` and `&h.r` are recorded; an element of a fixed array, and a bare name a type binder reads as the reference, are not, so the pair was cast to a pointer.

## Fix

At a slot that takes a reference to a reference, such an argument is addressed as any other place is. The pair itself is never what that slot takes.

## Verification

`tests/origins/reference-read-rule.test.yo`, "A str reference lent to a slot of a reference to a reference is its own place": the C compiler rejects it before the fix. `tests/origins/unsound/literal-str-pos.yo` prints array elements under ASan.
