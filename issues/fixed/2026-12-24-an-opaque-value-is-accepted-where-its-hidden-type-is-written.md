# An `Impl(Trait)` value is accepted where its hidden type is written

**Severity:** S2: an invalid program is accepted. A caller can depend on the type an `Impl(Trait)` result hides, so changing the body of the function that returns it breaks the caller. The program that runs is the one written. v0.2.92 is affected.

**Fixed:** 2026-12-25, v0.2.94.

Found 2026-12-24 by lane call-ref-reads, writing down what `H(Impl(Num))` accepts for [the generic struct over an opaque value](2026-12-23-a-generic-struct-made-by-a-generic-function-shows-the-hidden-type-of-an-opaque-value.md).

## Reproducer

```yo
{ println } :: import("std/fmt");
Num :: trait(get : (fn(self : &Self) -> i32));
C :: struct(n : i32);
impl(C, Num(get : (fn(self : &Self) -> i32)(self.n)));
mk :: (fn() -> Impl(Num))(C(n : i32(1)));
f :: (fn(h : &C) -> i32)(h.n);
main :: (fn() -> unit)({
  o := mk();
  println(f(&o));
});
export(main);
```

It compiles and prints `1`. Expected: E0601, expected `&C`, given `&Impl(Num)`. The value itself keeps the type private: `o.n` is an error, and so is a method that `Num` does not have.

The same holds at `f :: (fn(h : &H(C)) -> i32)` for an `H(Impl(Num))`, and at a binding: `(o : C) = mk();` is accepted, and a later `println(o.n)` then ends in `evaluate_function_call: arg not evaluated`, with no code.

## Root cause

`_compat_impl` (`src/types/compatibility.yo`) compares a type variable that is bound by comparing what it is bound to. An `Impl(Num)` is a type variable bound to its hidden type, so against `C` it was compared as `C`. A `return` and a body's tail did not reach the comparison: the synthesis of the return type (`src/evaluator/exprs/begin.yo`) binds `Impl(Num)` to `C` in the same way and reported success.

## Fix

An opaque value type and a type that is no type variable are incompatible, at any depth. The comparison the memos and the codegen use for identity (`Identity`) still reads the hidden type, since `Impl(Num)` and `C` are one C type. A return is compared after the synthesis where the value's type names an opaque type and the declared type names no type variable.

## Test

`tests/opaque-hidden-type-slot.test.yo`.
