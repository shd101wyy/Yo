# A trait's default body reads an impl's type variable that has the name of the associated type

**Severity:** S2 — a right program stops with an internal compiler error; renaming the impl's type variable is the way around it.

**Status:** open. Found 2027-01-01 beside
[the associated type of a trait's supertrait](fixed/a-trait-method-returning-option-of-self-item-under-a-where-clause-emits-an-undeclared-call.md),
whose fix covers the members that such an impl writes itself.

## Reproducer

```yo
{ println } :: import("std/fmt");
Source :: trait(Item : Type, first : (fn(self : &Self) -> Self.Item));
Peek :: trait((again : (fn(self : &Self) -> Option(Self.Item))) ?= (self -> .Some(self.first())), where(Self <: Source));
Tagged :: (fn(comptime(T) : Type) -> comptime(Type))(struct(n : T));
impl(generic(Item : Type), where(Item <: Copy), Tagged(Item), Source(Item : i32, first : (self -> i32(5))));
impl(generic(Item : Type), where(Item <: Copy), Tagged(Item), Peek());
main :: (fn() -> unit)(println(Tagged(bool)(n : true).again().unwrap_or(i32(0))));
export(main);
```

```text
error[E1301]: internal compiler error: there is no C for the function __yo_user_main: unlowered: refused
```

Expected: `5`. With `generic(T : Type)` in both impls it prints `5`.

## Cause

An associated type in a signature is a type variable that is known by its name. A default body of a generic impl is the trait's own function with the impl's type variables bound beside it (`_stamp_impl_forall_on_method`, `src/evaluator/values/impl.yo`), so when the function is compiled for `Tagged(bool)`, the `Item` of its own signature finds the impl's `Item`, `bool`. The type that the impl registers for the member is right.

## Direction

Give the default of a generic impl a copy of its own with the replaced signature, as a concrete impl does (`_mint_trait_default`).
