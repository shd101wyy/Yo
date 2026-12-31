# A method of a generic struct over an `Impl(Trait)` value emits invalid C when the value's function takes a reference

**Severity:** S2: a valid program does not compile. The C compiler rejects the output. v0.2.92 is affected.

**Fixed:** 2026-12-24, v0.2.94.

Found 2026-12-24 by lane call-ref-reads, writing the list row of `tests/opaque-generic-struct.test.yo`.

## Reproducer

```yo
{ println } :: import("std/fmt");
Num :: trait(get : (fn(self : &Self) -> i32));
C :: struct(n : i32);
impl(C, Num(get : (fn(self : &Self) -> i32)(self.n)));
mk :: (fn(n : i32, s : &i32) -> Impl(Num))(C(n : n));
H :: (fn(comptime(T) : Type) -> comptime(Type))(struct(v : T, n : i32));
impl(generic(T : Type), H(T), count : (fn(self : &Self) -> i32)(self.n));
hold :: (fn(generic(T : Type), v : T) -> H(T))({
  h := H(T)(v : v, n : i32(5));
  println(h.count());
  h
});
main :: (fn() -> unit)({
  k := i32(1);
  h := hold(mk(i32(3), &k));
  println(h.count());
});
export(main);
```

```
error: indirection requires pointer operand ('__yo_t_…' (aka 'struct __yo_t_…_struct') invalid)
    return (*__yo_v_self).__yo_v_n;
yo: error: compile: C compiler failed (exit 1)
```

Expected: `5` and `5`. An `ArrayList` made by a generic function fails in the same way. Without the parameter `s : &i32` the program compiles.

## Root cause

`mk` takes a reference, so its opaque result carries that reference's origin (GENERATORS G7). A `&T` parameter is passed by pointer when a parameter's type carries an origin (`fn_param_is_ptr_borrow`), and by value otherwise. The specialization of `count` asked the question twice, of two spellings of one type:

- its body, of `H(Impl(Num))`, which carries the origin: `self` is bound as a pointer and read as `(*self)`;
- its registered signature, of `H(C)`, because `_bake_record_slots` writes the hidden type there: `self` is passed by value.

## Fix

`_specialized_pointer_borrows` (`src/evaluator/calls/helper.yo`) asks it of the types the signature is registered with, and corrects a binding that disagrees. By value is right for `H(C)`: a type that holds no reference cannot store one. A hidden type that does hold a reference carries an origin itself, and both spellings then say by pointer.

## Test

`tests/opaque-generic-struct.test.yo`, "an opaque value made from a reference" and "a list".
