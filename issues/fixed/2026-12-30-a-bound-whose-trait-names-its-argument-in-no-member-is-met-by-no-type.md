# A bound whose trait names its argument in no member is met by no type

**Severity:** S2 — right code is refused: a type that has the bound's impl does not get the trait of the generic impl.

- Filed: 2026-12-30, found while judging the `where` of a method's impl (`issues/fixed/2026-11-13-a-method-call-ignores-a-generic-impls-where-clause.md`).
- Status: FIXED in v0.2.98.

## Reproducer

```yo
{ println } :: import("std/fmt");
Tag :: (fn(comptime(A) : Type) -> comptime(Trait))(trait(tag : (fn(self : &Self) -> i32)));
Go :: trait(go : (fn(self : &Self) -> i32));
Both :: struct(k : i32);
impl(Both, Tag(i32)(tag : (self -> i32(32))));
impl(Both, Tag(bool)(tag : (self -> i32(1))));
Tagged :: (fn(comptime(G) : Type, comptime(A) : Type) -> comptime(Type))(struct(g : G, a : A));
impl(generic(G : Type, A : Type), where(G <: Tag(A)), Tagged(G, A), Go(go : (self -> self.g.tag())));
use_go :: (fn(generic(X : Type), x : &X, where(X <: Go)) -> i32)(x.go());
main :: (fn() -> unit)({
  b := Tagged(Both, bool)(g : Both(k : i32(0)), a : true);
  println(use_go(&b));
});
export(main);
```

```text
error[E0602]: Type Tagged(Both, bool) does not implement required trait Go.
```

It prints `1` after the fix.

## Root cause

The trait predicate (`try_match_generic_impl`, `src/evaluator/values/impl.yo`) judges a clause as it is stored when the clause's trait names none of the impl's parameters. `_where_trait_mentions_no_forall` read the trait's members only. No member of `Tag(A)` names `A`, so `Both <: Tag(A)` was asked with `A` open, and no type implements that instance.

## Fixed (v0.2.98)

The arguments a trait instance records (`lookup_trait_type_args`, `lookup_trait_value_args`) count as mentions, and `_param_clause_holds` compares them with the arguments of the impl it finds. A clause with an open value argument (`where(G <: Cap(N))`) is not judged at the call: `issues/fixed/2026-12-30-a-where-bound-whose-trait-takes-a-number-is-not-judged-at-the-call.md`. Test: `tests/type-soundness.test.yo`.
