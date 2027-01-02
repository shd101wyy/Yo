# A reference to a place that holds a function is made with another function type

**Severity:** S1: a program with no `unsafe` reads freed memory.

**Fixed:** v0.2.100, with `tests/origins/unsound/function-reference-*.yo`.

```yo ignore
FS :: (fn(x : &(i32, static)) -> unit);
FA :: (fn(x : &i32) -> unit);
H :: struct(f : FS);
g :: (fn(h : &H) -> &FA)(&h.f);
```

`f` may keep what it is given for the life of the program, and the caller of `g` reads a function that promises not to. `g(&h).*(&y.*)` with a `Box` `y` that ends leaves a dangling reference in a global. v0.2.99 accepts it. The other direction is as wrong through a `&mut`: `(fn(h : &mut H) -> &mut FS)(&mut h.s)` over a field of type `FA` lets the caller store a function that keeps its argument where the owner reads one that does not.

## Root cause

The type of a function value has no origin position, so no flow of the facts carries what it says, and `function-flows.yo` compares the two types wherever a function value moves: a `use`, a cast, an aggregate, a call. A `ref` moves no value and was left out. A `&h.f` in an argument, a field or a payload was caught, since the reference goes into a temporary of its own type first and the temporary is moved; a result and an assignment take the `ref` directly. The same file compared the parts of an `aggregate` and the operand of a cast with the type that the statement makes, and never that type with its destination: `(fn(h : &H) -> Tuple(&FA, i32))((&h.f, i32(1)))` was accepted too.

## Fix

A `ref` of a place that holds a function is compared with the type of the reference that it fills: both ways for a `&mut`, and for a `&` from what the place holds to what the reference says (E0923). What an `aggregate` or a cast makes is compared with its destination as well, so each assignment is.
