# A type variable named only by `where` bounds ends in an internal compiler error

**Severity:** S3 — the program is refused either way; the diagnostic is wrong.

**Found:** 2026-12-29, by an independent test of the borrow checker. v0.2.95 does the same. **Status:** OPEN.

## Reproducer

```yo
Mk :: (fn(comptime(U) : Type) -> comptime(Trait))(trait(mk : (fn(self : &Self) -> U)));
Get :: (fn(comptime(T) : Type) -> comptime(Trait))(trait(get : (fn(self : Self) -> T)));
C1 :: (fn(comptime(T) : Type) -> comptime(Type))(struct(c : T));
S1 :: (fn(comptime(T) : Type) -> comptime(Type))(struct(c : T));
impl(generic(T : Type), C1(T), Get(T)(get : (fn(self : Self) -> T)(self.c)));
impl(generic(T : Type), where(T <: Copy), S1(T), Mk(C1(T))(mk : (fn(self : &Self) -> C1(T))(C1(T)(c : self.c))));
go :: (fn(generic(S : Type, U : Type, T : Type), s : &S, v : T, where(S <: Mk(U)), where(U <: Get(T))) -> T)({
  u := s.mk();
  u.get()
});
main :: (fn() -> unit)({
  k := S1(i32)(c : i32(1));
  _ := go(&k, i32(2));
});
export(main);
```

```text
error[E1301]: internal compiler error: `get` in a generic body: the receiver has type `C1(i32)`, 0 reference(s) above the type parameter `U`, which is `i32` here. This is a bug in the Yo compiler, not in your program.
```

## Root cause

`U` is named by no parameter and not by the result, so nothing infers it from `S <: Mk(U)`: with a concrete `impl(S, Mk(C))` the call is E0602. With a generic impl the call goes on, and the `where` clause re-applied at the call (`reapply_where_clause_exprs_for_call`, `src/evaluator/calls/helper.yo:7803`) leaves `U` bound to the argument of its own bound: `U <: Get(T)` gives `U = T` (pass a `bool` for `v` and the message says `U` is `bool`). The body's `u.get()` then finds a receiver that is not a `U` (`type_parameter_self_of`, `src/evaluator/calls/function.yo:756`).

## Recommendation

A call that leaves a `generic` variable unsolved, when the body or a bound needs it, is E0613, as for one that appears in the result.

## What to write instead

Pass the types: `go(generic(S1(i32), C1(i32), i32), &k, i32(2))`.
