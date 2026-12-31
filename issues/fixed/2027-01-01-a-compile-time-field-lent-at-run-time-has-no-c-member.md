# A compile-time field that is lent when the program runs has no C member

**Severity:** S2: a program that `yo check` accepts does not compile.

**Status: FIXED** (v0.2.99). Found 2027-01-01 by lane s2-generics, in a check of the release notes.

## Reproducer

```yo
{ println } :: import("std/fmt");
H :: struct(n :: i32(7), k : i32);
S :: struct(comptime(n) : i32, k : i32);
main :: (fn() -> unit)({
  h := H(k : i32(1));
  s :: S(n : i32(9), k : i32(1));
  println(`${h.n} ${s.n}`);
});
export(main);
```

```
error: no member named '__yo_v_n' in 'struct __yo_t_10904292807873702674_struct'
```

Through `--backend llvm`: `error[E1510]: ... layout: the field n of H has no storage`. A read by value, `m := h.n`, compiles.

## Root cause

A template string lends what it prints, and so does any `&T` parameter. `constant_place_of` (`src/constant-object.yo`) said that `C.f` is a part of the object of `C`. A compile-time field, `n :: v` or `comptime(n) : T`, has no storage in a value of its struct, so there is no such part.

## Fix

The field is an object of its own, of static storage, as a constant is: one for the type when its declaration gives the value, one for each constant that holds it when a construction does. A method may return `&self.n`: the object is not the frame's.

The object that the field is read off still runs, once, when it is computed (`&make().tag`): `static_lend` leaves that form to `lower`, and `lower_path` gives the constant after the object.

## Test

`tests/constant-lend.test.yo`, "a compile-time field" and "a compile-time field of a call's result".

A call with an argument, `make(i32(1)).n`, has another fault, by value too: `issues/2027-01-01-a-constant-field-read-off-a-call-with-an-argument-has-no-c-member.md`.
