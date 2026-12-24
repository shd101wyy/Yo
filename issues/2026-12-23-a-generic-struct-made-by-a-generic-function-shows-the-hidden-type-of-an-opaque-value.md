# A generic struct returned by a generic function shows the hidden type of an `Impl(Trait)` value in its field

**Severity:** S1: wrong code. `h.v.get()` runs the concrete type's own `get`, not the member of the trait that the value's type names. The checker also accepts members that `Impl(Num)` does not have. v0.2.92 is affected.

Found 2026-12-23 by lane call-ref-reads, testing [the member an opaque value runs](fixed/2026-12-23-a-method-on-an-opaque-value-runs-the-types-first-member-of-that-name.md).

## Reproducer

```yo
{ println } :: import("std/fmt");
Num :: trait(get : (fn(self : &Self) -> i32));
C :: struct(n : i32);
impl(C, get : (fn(self : &Self) -> i32)(self.n + i32(1000)), only : (fn(self : &Self) -> i32)(i32(77)));
impl(C, Num(get : (fn(self : &Self) -> i32)(self.n)));
H :: (fn(comptime(T) : Type) -> comptime(Type))(struct(v : T));
hold :: (fn(generic(T : Type), v : T) -> H(T))(H(T)(v : v));
mk :: (fn() -> Impl(Num))(C(n : i32(1)));
main :: (fn() -> unit)({
  h := hold(mk());
  println(h.v.get());
  println(h.v.only());
});
export(main);
```

v0.2.92 accepts it and prints `1001` and `77`. Expected: `1` for the first, and E0610 for the second, as for `mk().only()`. An unknown member's message names the hidden type: `No method "nope" on C`.

## What keeps the opaque type

Measured with the compiler of `v0293/train-b` (`0a4f352cb6`):

| the value goes through | its type afterwards |
| --- | --- |
| `id :: (fn(generic(T : Type), x : T) -> T)(x)` (v0.2.92) | `Impl(Num)` |
| a function that returns `Option(T)`, or a generic enum of one's own | `Impl(Num)` |
| a tuple `(mk(), i32(2))` | runs the trait's member |
| a function that returns a generic struct `H(T)` | `C` |

## Root cause

Not traced. The difference between a struct and an enum points at the result type of the call (`_evaluate_funcval_runtime_call`, `src/evaluator/calls/function.yo`): a struct result that carries type arguments is evaluated again from its expression (`rre_era_suspect`), an enum result is not.
