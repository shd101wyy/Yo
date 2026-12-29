# A function bound in the `where` of an impl is dropped

**Severity:** S2 (an impl applies to types that its bound excludes, and a right program is refused)

**Status:** fixed in v0.2.97, together with the ties of an impl.

`impl(generic(F : Type), where(F <: (Fn(v : i32) -> i32)), W(F), ...)`: the bound is evaluated and then forgotten.
`_try_lookup_trait_type` (`src/evaluator/values/impl.yo`) gives a type only for a trait (`TraitT`), and a function bound is
a `FnTraitT`, so `_collect_impl_where_constraints` neither records it as a constraint of the impl nor stamps it on `F`.

## 1. The impl applies where the bound does not hold

```yo
{ println } :: import("std/fmt");
W :: (fn(comptime(F) : Type) -> comptime(Type))(struct(f : F));
Tag :: trait(tag : (fn(self : &Self) -> i32));
impl(generic(F : Type), where(F <: (Fn(v : i32) -> i32)), W(F), Tag(tag : (fn(self : &Self) -> i32)(i32(2))));
main :: (fn() -> unit)({
  w := W(bool)(f : true);
  println(&w.tag());
});
export(main);
```

Accepted by develop at d51c6650f5; `W(bool)` has no `Tag`, so this should be E0610. No program that breaks at run time is
known: a member whose body calls the value is typed again for each instance, and there the call is refused (E0610 for a
`bool`, E0601 for a closure of another type). The message then names the body of the impl and not the bound.

## 2. The loan pass does not know what the bound says

The type of a member has an `F` without a bound, so what the body may know of it is missing: that a value of `A` can come
to be in a `B`, by `F <: (FnMut(item : A) -> B)`. `IterMap(I, B, F).next` is refused (E0923) wherever `A` and `B` are
types that hold a borrow, and since v0.2.96 the pass decides too:

```yo
{ println } :: import("std/fmt");
H :: (fn(comptime(o) : Origin) -> comptime(Type))(struct(r : &(i32, o)));
W :: (fn(comptime(A) : Type, comptime(B) : Type, comptime(F) : Type) -> comptime(Type))(struct(seen : Option(A), last : Option(B), f : F));
impl(
  generic(A : Type, B : Type, F : Type),
  where(F <: (FnMut(item : A) -> B)),
  W(A, B, F),
  step : (fn(self : &mut Self, item : A) -> B)((self.f)(item))
);
mk :: (fn(generic(A : Type, B : Type, F : Type), first : A, f : F, where(F <: (FnMut(item : A) -> B))) -> W(A, B, F))(W(A, B, F)(seen : .Some(first), last : .None, f : f));
main :: (fn() -> unit)({
  x := i32(7);
  mut(w) := mk(H(x)(r : &x), (v : H(x)) => v);
  println(w.step(H(x)(r : &x)).r);
});
export(main);
```

```text
error[E0923]: Cannot return a value that holds what `A` may hold: the type there is declared over what `B` may hold, and nothing says that what `A` may hold lives as long, so the reference could outlive what it points into.
```

`l.into_iter().map(h => h)` over a list of `H(x)` is the same refusal inside `std`.

## Fix (v0.2.97)

- The bound is stamped on `F` as the other bounds are, so the body knows it, and what it lets the body know each call makes
  true (`2026-12-29-a-call-by-a-trait-does-not-make-the-ties-of-the-impl-true.md`).
- `_function_bounds_hold` (`src/evaluator/values/impl.yo`) judges it where the other bounds of an impl are judged: when a type
  is asked for a trait (a bound of a function, `Type.impls`, a `Dyn`), and for a blanket impl. `W(bool)` has no `Tag` there.

A direct call, `w.tag()` on a `W(bool)`, does not ask for the trait and still finds the member, as with a bound that is a
trait: `issues/2026-11-13-a-method-call-ignores-a-generic-impls-where-clause.md`.

Tests: `tests/impl-function-bound.test.yo`.
