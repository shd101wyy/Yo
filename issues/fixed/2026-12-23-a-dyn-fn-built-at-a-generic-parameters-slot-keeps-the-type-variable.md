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

Two walks did not read the signature inside a `Dyn(Fn(...))`: the one that collects a type's variables (`_collect_some_types_into`,
`src/types/utils.yo`), so the slot looked closed over `T`, and the one that decides which arguments wait for the others. `dyn(&g)` took the
open slot as its type and built a vtable over it.

## Fix

The first walk reads the signature. A `dyn(v)` argument at such a slot is matched after the others, as a function literal is
(`fn_literal_arg_is_deferred`, `src/evaluator/calls/helper.yo`).

## Test

`tests/dyn-generic-slots.test.yo`: before and after the argument that binds `T`, `T` in the result, a box with its type and one that is built there.

A call with such a parameter in a box, `f : Box(Dyn(Fn(x : &T) -> i32))`, was refused by the check of YIR (V4: "is not its definition's
`Box(Dyn(Fn(&T) -> i32))`"), so the tree printer gave the C of its body and `--backend llvm` E1510. The comparison did not see the `T` that a
trait object in a type argument spells (`_is_instance`, `src/yir/validate.yo`).
