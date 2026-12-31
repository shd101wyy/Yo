# A generic body calls the inherent method, not the bound trait's, on a receiver of type `F(A)`

**Severity:** S2 — in a function that is generic over a type constructor, `x.m()` runs another function than the one its bound names, silently, when the constructor it is called with has an inherent method of that name.

**Found**: 2026-12-31, compiling the `Functor` example of `docs/en-US/ADVANCED_TYPES.md`.

## Reproducer

```yo
{ println } :: import("std/fmt");
Wrap :: (fn(comptime(T) : Type) -> comptime(Type))(struct(v : T));
Tagged :: (fn(comptime(F) : (fn(comptime(T) : Type) -> comptime(Type))) -> comptime(Trait))(
  trait(tag : (fn(self : &Self) -> i32))
);
impl(generic(T : Type), Wrap(T), tag : (fn(self : &Self) -> i32)(i32(1)));
impl(generic(T : Type), Wrap(T), Tagged(Wrap)(tag : (fn(self : &Self) -> i32)(i32(2))));

tag_of :: (fn(generic(F : (fn(comptime(T) : Type) -> comptime(Type)), A : Type), x : &F(A), where(F(A) <: Tagged(F))) -> i32)(
  x.tag()
);

main :: (fn() -> unit)({
  w := Wrap(i32)(v : i32(0));
  n := tag_of(&w);
  println(&n); // prints 1; the bound's `tag` gives 2
});
export(main);
```

`yo compile` accepts it, and the program prints `1`. `x` has the type `F(A)`, and the only
thing the body knows of `F(A)` is the bound, so `x.tag()` is `Tagged(F)`'s `tag`, which gives
`2`. The qualified form `(F(A) <: Tagged(F)).tag(x)` prints `2`, and so does the same
function over a bare parameter, `generic(T : Type), x : &T, where(T <: Tr)`.

With a method that has type parameters of its own, the fault shows as an error instead. With
`Functor(F)`'s member named `map`, `container.map(generic(A, B), f)` over an `Option(i32)` is

```text
error[E0603]: This call writes 2 type arguments, and the function has no type parameter for this one: it declares 1: `B`.
```

because the call reached std's `Option.map`.

## Root cause

A specialization evaluates a clone of the body with its parameters bound, so the receiver no
longer shows that it was abstract. The check of the body records per call site which traits the
bounds supplied the method from (`g_bound_method_sites`, `src/evaluator/calls/function.yo`), and a
specialization takes its candidates from those. The record is made only when the receiver is a type
variable (`_is_type_variable_receiver`). `F(A)` is the application of one, so nothing is recorded, and
the specialization finds the inherent method first.

`issues/fixed/2026-12-03-a-generic-impl-body-calls-the-specializations-inherent-method-instead-of-the-bound-traits.md`
is the same fault for a bare type variable.

## Fix

Not written. The record has to be made for a receiver whose type is the application of a
type variable too. A receiver with a known constructor, such as `Wrap(A)`, is not one: there
the inherent method is in scope and comes first, as in Rust.
