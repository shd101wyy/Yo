# A named function `-> Option(&i32)`, given for an `Impl(Fn(…) -> Option(T))` slot, has another C type than the slot

**Severity:** S2 — a right program passes `yo check` and its C does not compile.

**Found:** 2026-12-25, while judging the rows of the parked branch `v0292/deref-store-root` with a compiler built from develop (it has #2723).

## Reproducer

```yo
{ println } :: import("std/fmt");
Pair :: (fn(comptime(A) : Type, comptime(B) : Type) -> comptime(Type))(struct(a : A, b : B));
apply :: (fn(generic(T : Type), t : &Pair(i32, T), f : Impl(Fn(x : &Pair(i32, T)) -> Option(T))) -> Option(T))(f(t));
give :: (fn(x : &Pair(i32, &i32)) -> Option(&i32))(.Some(x.b));
main :: (fn() -> unit)({
  n := i32(1);
  h := Pair(i32, &i32)(a : i32(2), b : &n);
  keep := apply(&h, give);
  match(keep, .Some(r) => println(r), .None => ());
});
export(main);
```

`yo compile --cc clang` (the names of the C types are shortened):

```text
error: initializing 'S1' (aka 'struct S1_struct') with an expression of incompatible type 'S2' (aka 'struct S2_struct')
error: returning 'S1' (aka 'struct S1_struct') from a function with incompatible result type 'S2' (aka 'struct S2_struct')
```

The same call with a closure (`apply(&h, x => .Some(x.b))`) compiles and runs.

## Root cause

Not traced. `apply`'s result is `Option(T)` at `T := &i32`, and `give`'s is `Option(&i32)` as its own signature writes it; the two get different C structs.
