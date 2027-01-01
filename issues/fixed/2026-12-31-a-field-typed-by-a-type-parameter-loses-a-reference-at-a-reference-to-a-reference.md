# A field typed by a type parameter loses a reference at `T := & &U`, and its clone at `T := &U`

**Severity:** S2 — right programs are refused.

**Status:** FIXED in v0.2.99. Found 2026-12-31 with a compiler of e298e7ce56 (Linux x86_64, clang).

## Reproducer

```yo
{ String } :: import("std/string");
H :: (fn(comptime(T) : Type) -> comptime(Type))(struct(v : T));
get :: (fn(generic(T : Type), x : H(T)) -> T)(x.v);
copy :: (fn(generic(T : Type), x : &H(T), where(T <: Clone)) -> T)(x.v.clone());
main :: (fn() -> unit)({
  s := String.from("one");
  r := &s;
  _a := get(H(& &String)(v : &r));
  h := H(&String)(v : r);
  _b := copy(&h);
});
export(main);
```

`get`: E0604, "Function body has type `&String`, but the declared result type is `&&String`". `copy`: E1301, "the receiver has type `str`, 0 reference(s) above the type parameter `T`, which is `&String` here". The clones of an `Option`, a tuple and a list over `& &U` failed with E0601 or E0604.

## Root cause

A field that holds a reference is read as the place it refers to, and the read becomes the reference where one is wanted. Both steps told the two apart by "the type is a reference", which at `& &U` is true of both. `_projection_result_as_reference` (`src/evaluator/exprs/dispatch.yo`) asks `reference_field_read_is_place` now. `_try_structural_copy_clone` (`src/evaluator/calls/function.yo`) compares what it read with what the type parameter is, and the method lookup does not read through a field whose type parameter is a reference before the clone's own rule is asked.

Test: `tests/reference-type-arguments-nested.test.yo`, "a field typed by the type parameter, at two references" and "std clones what holds two references".
