# A `&str` lent to a generic `&T` parameter beside one that holds a reference emits invalid C

**Fixed** 2026-12-23 (v0.2.93).

**Severity:** S2 — a valid program passes `yo check` and its C does not compile.

Found 2026-12-23 by lane `v93-ref-instance-param`, on develop's merge in `5610f18a58` and with that lane's fix.

## Reproducer

```yo
{ println, Display } :: import("std/fmt");
H :: (fn(comptime(T) : Type) -> comptime(Type))(struct(v : T));
pick :: (fn(generic(T : Type, U : Type), a : &T, h : &H(U), where(T <: Display)) -> unit)(println(a));
main :: (fn() -> unit)({
  a := i32(7);
  h := H(&i32)(v : &a);
  s := "abc";
  pick(&s, &h);
});
export(main);
```

```text
error: used type '__yo_str' where arithmetic or pointer type is required
  println_…((__yo_str)(__yo_v_a));
```

Without `h` the program compiles and prints `abc`.

## Root cause

`fn_param_is_ptr_borrow` passes every `&T` parameter by pointer once one parameter's type may hold a reference. `h` does, so the prototype has `__yo_str* a` at `T = &str`; without `h` it has `__yo_str a`. The body reads `a` as the pair in both cases: codegen's `_reads_own_fat_reference` (`src/codegen/exprs/atom.yo`) takes a variable of type `&str` as its own storage.

For a thin `T` the same disagreement was `issues/fixed/2026-12-22-a-generic-reference-parameter-over-a-reference-instance-is-lent-one-pointer-too-many.md`. Its fix marks the binding as a reference, which `_reads_own_fat_reference` ignores: tried on `82c98c7c14`, with the same C.

## Fix

A parameter over a reference is always passed as a pointer now (`slot_is_over_a_reference`, `src/types/utils.yo`; `issues/fixed/2026-12-23-a-parameter-over-a-reference-to-a-static-reference-loses-a-pointer-level-in-c.md`), and a string literal at a type parameter mints the slot `&str` (`_ref_value_arg_pointee`, `src/evaluator/calls/helper.yo`). Every shape above compiles and runs on the build with both. Which of the two closes which shape was not measured.

Test: `tests/generic-ref-instance-param.test.yo`, "a &str that is not static, at a parameter over a type parameter" and "a string literal at a parameter over a type parameter".
