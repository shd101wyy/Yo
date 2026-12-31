# A `Dyn(Fn(...))` built at a generic parameter's slot keeps the type variable

**Severity:** S2. Two valid programs are refused, one by the C compiler and one with E0601. v0.2.92 has both.

Found 2026-12-23 while testing `issues/fixed/2026-12-23-a-call-through-a-function-value-in-a-generic-body-passes-its-argument-by-the-generic-signature.md`.

## Reproducer

```yo
{ println } :: import("std/fmt");
add1 :: (fn(x : &i32) -> i32)(x.* + i32(1));
ap :: (fn(generic(T : Type), t : &T, f : &Dyn(Fn(x : &T) -> i32)) -> i32)(f(t));
main :: (fn() -> unit)({
  n := i32(3);
  g := add1;
  println(ap(&n, &dyn(&g)));
});
export(main);
```

`yo check` accepts it. In C the vtable entry takes a `void*` for `x`, and both the entry's body and the call pass an `i32`:

```text
error: incompatible pointer to integer conversion passing 'void *' to parameter of type 'int32_t'
error: incompatible integer to pointer conversion passing 'int32_t' to parameter of type 'void *'
```

With the box by value, `f : Box(Dyn(Fn(x : &T) -> i32))` given a `Box(Dyn(Fn(x : &i32) -> i32))`, the call is E0601, `Expected: "Box(Dyn(Fn(&T) -> i32))"`, although `t` has already bound `T`.

A Dyn that has its type before the call works: `(d : &Dyn(Fn(x : &i32) -> i32)) = dyn(&g); ap(&n, d)`.

## Root cause

Not investigated. The first form takes the slot's type as the Dyn it builds, before `T` is replaced by what `t` bound it to. The second compares the parameters of the two `Fn` types without the binding.
