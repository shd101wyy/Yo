# `max` and `min` of `Ord` do not compile for a reference

**Severity:** S2 — `ra.max(rb)` on two `&i32`, and a generic body that calls `a.max(b)` with `T = &i32`, are refused with an error inside the standard library.

**Fixed:** v0.2.100 for `ra.max(rb)` and `ra.min(rb)`. Test: `tests/impl-ref.test.yo`. The generic body `larger(&a, &b)` has a second cause and stays refused: `issues/2027-01-01-a-generic-body-that-passes-on-two-references-is-e0923.md`.

Found 2027-01-01 by the docs sweep for v0.3.0 (the docs base 5cfecd1a64). `Ord(&T)` holds for every `T` with `Ord(T)`, so `where(T <: Ord(T))` accepts `T = &i32` and `ra < rb` works.

## Reproducer

```yo
{ println } :: import("std/fmt");

larger :: (fn(generic(T : Type), a : T, b : T, where(T <: Ord(T))) -> T)(a.max(b));

main :: (fn() -> unit)({
  a := i32(1);
  b := i32(4);
  r := larger(&a, &b);
  println(r); // should print 4
});
export(main);
```

```text
error[E0601]: `&other` lends the reference `other` itself (a `&&i32`), and parameter "lhs" takes `&i32`: nothing coerces a reference to a reference into a reference to its referent.
note: raised here, inside the standard library
    --> std/prelude.yo:839:30
839 |             unsafe(Self.(<)(&other, &self)) => self,
note: in `larger` with T = &i32, instantiated here
```

The same body written with the operator, `cond((a < b) => b, true => a)`, compiles and is right (`tests/impl-ref.test.yo`, `_g3_max`). `xs.iter().max()` works too, since the iterator's `max` does not use `Ord.max`.

## Cause

The provided members `max` and `min` of `Ord` (`std/prelude.yo`) call `Self.(<)(&other, &self)`. With `Self = &i32` the parameter `lhs : &Self` is a `&&i32`, and the call by the name of the type takes the parameter for a `&i32`. The operator form selects the impl over `&T` and lends the storage of the bindings.

## Fix

`Ord(&T)` writes `max` and `min` itself, as it writes `cmp`, by the order of the referents.
