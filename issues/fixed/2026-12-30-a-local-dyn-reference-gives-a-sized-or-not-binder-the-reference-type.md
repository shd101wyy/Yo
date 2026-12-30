# A local that holds a reference gives a `&T` binder the reference's type

**Severity:** S2. A generic function over `&T` got another `T` for a local that holds a reference than for a binding of the same reference: a
wrong size, and for a slot such as `&Option(T)` an internal compiler error (E1301).

**Status:** fixed (v0.2.98).

## Reproducer

```yo
{ println } :: import("std/fmt");
N :: trait(name : (fn(self : &Self) -> u8));
W :: struct(a : i64, b : i64, c : u8);
impl(W, N(name : ((self : &Self) -> self.c)));
sz :: (fn(generic(T : ?Sized), r : &T) -> usize)(size_of_val(r));
via :: (fn(d : &Dyn(N)) -> usize)(sz(d));
main :: (fn() -> unit)({
  w := W(a : i64(1), b : i64(2), c : u8(3));
  (d : &Dyn(N)) = dyn(&w);
  a := sz(d);
  println(&a);
  b := via(d);
  println(&b);
});
export(main);
```

It printed `16` and `24`; both are `24`. The same with any local that holds a reference: `t := ident(&w)` (8 for 24), a `&str` (16 for 5), a
`&[u16]`, and a method's argument.

## Root cause

A binding of a reference (a parameter, `(h : &W) = idr(&w)`) is read as the place it refers to. A local that HOLDS a reference is a value of
type `&W`, and `reference_argument_as_referent` (`src/evaluator/calls/helper.yo`) rewrites such a bare argument to the referent. It left every
slot whose type was still open as it was, so the binder of `r : &T` was solved to `&W`.

## Fix

An open slot takes the referent, as for a binding; the reference itself is taken only where the slot's type is known and is that reference. A
call that needs `T = &W` for one argument and passes the held reference bare for a `&T` one is now E0601, as with a binding: write `&held`.

Test: `tests/unsized-pointers.test.yo`.
