# A call by a trait does not make the ties of the impl's `where` true

**Severity:** S1

An impl's `where` can tie two parts of its type: with `where(S <: Sink(R))` a member of `Pump(S, R)` may put what `R` holds
into `S`. The body has that as known, and every caller has to make it true. A caller that reads the call by the signature
of the TRAIT sees one `&mut Self` and does not. Both checkers accept the program, in v0.2.96 as in v0.2.95, and it is a use
after free (ASan: stack-use-after-scope).

The same member as an inherent one (`p.go()`) is refused by the loan-facts pass (E0911): its own signature names `S` and `R`.

## Reproducer

`tests/origins/unsound/store-between-parts-of-self-by-a-trait-call.yo`, and
`tests/origins/unsound/store-between-parts-of-self-through-a-bound.yo` for `drive(p : &mut P)` with `where(P <: Run)`:

```yo
{ println } :: import("std/fmt");
{ replace } :: import("std/mem");
{ ArrayList } :: import("std/collections/array-list");
H :: (fn(comptime(o) : Origin) -> comptime(Type))(struct(r : &(i32, o)));
Sink :: (fn(comptime(T) : Type) -> comptime(Trait))(trait(take : (fn(self : &mut Self, v : T) -> unit)));
Bag :: (fn(comptime(T) : Type) -> comptime(Type))(struct(held : ArrayList(T)));
impl(generic(T : Type), Bag(T), Sink(T)(take : (fn(self : &mut Self, v : T) -> unit)(self.held.push(v))));
Pump :: (fn(comptime(S) : Type, comptime(R) : Type) -> comptime(Type))(struct(s : S, r : Option(R)));
Run :: trait(run : (fn(self : &mut Self) -> unit));
impl(
  generic(S : Type, R : Type),
  where(S <: Sink(R)),
  Pump(S, R),
  Run(
    run : (fn(self : &mut Self) -> unit)({
      (mut(none) : Option(R)) = .None;
      match(replace(&mut self.r, none), .Some(v) => self.s.take(v), .None => ());
    })
  )
);
main :: (fn() -> unit)({
  y := i32(1);
  mut(first) := ArrayList(H(y)).new();
  first.push(H(y)(r : &y));
  mut(b) := Bag(H(y))(held : first);
  {
    x := i32(7);
    mut(p) := Pump(Bag(H(y)), H(x))(s : b, r : .Some(H(x)(r : &x)));
    p.run();
    b = replace(&mut p.s, Bag(H(y))(held : ArrayList(H(y)).new()));
  };
  println(&b.held(b.held.len() - usize(1)).r.*);
});
export(main);
```

## Root cause

`_enter_bound_stores` (`src/evaluator/yir-build/walk.yo`) gives the body `'R.0 <= 'S.0` from the bounds of the impl's
variables (`bound_flows`, `src/evaluator/loans/relate.yo`). `_bound_stores` (`src/evaluator/loans/derive.yo`) enters the same
flow at a call, from the variables of the signature that the call is read by. For a member of a trait that is the trait's
(`_trait_signature`, `src/evaluator/yir-build/calls.yo`), whose one variable is `Self`.

The tie belongs to the use of the type as an implementor of the trait: a call by the trait's signature, a type argument that
the trait bounds, and an erasure to a `Dyn`. There the parts of the type have to have what the impl's `where` says.

## The refusal that waited for the same repair

`Iterator.map` whose closure returns a struct with a borrow (`l.into_iter().map(h => h)` over an `H(x)`) was E0923 in
v0.2.96. The body of `IterMap(I, B, F).next` puts what `I` holds into a `B`, and knew nothing of it: the `A` that ties them
stands in no slot (`where(I <: Iterator(Item := A), F <: (FnMut(item : A) -> B))`). To tell the body alone would have opened
this hole for one more kind of impl
(`2026-12-29-a-map-whose-result-has-the-type-of-its-item-is-refused.md`).

## Fix (v0.2.97)

`src/evaluator/loans/ties.yo` reads the ties of an impl off its `where`, and both sides use the one answer:

1. A body knows the ties that its signature's bounds make possible (`own_ties`), and a member of an impl those that the
   impl's `where` makes between the parts of the receiver (`member_ties`, `_know_ties` in `yir-build/walk.yo`).
2. A call makes them true (`_impl_ties`, `loans/derive.yo`): for each type variable of the signature, what the impls by
   which its type has the bound's trait tie (`ties_of`), through the impls that those need in turn.
3. `Self` in a trait's own signature has no bound, so the record of the callee carries the trait whose member it is
   (`FnRef.of_trait`), also for a default member (`default_member_trait`).
4. A function bound in the `where` of an impl was dropped before it reached the binder; it is stamped now
   (`_stamp_function_bound`, `values/impl.yo`;
   `issues/fixed/2026-12-29-a-function-bound-in-the-where-of-an-impl-is-dropped.md`).

An impl that may be the one which gives the trait counts, without a proof that it is; so a type with two impls of one
trait has the ties of both.

Tests: `tests/origins/unsound/store-between-parts-of-self-*`, `result-of-a-function-*`, `result-by-a-trait-call-of-a-function-*`
and `store-an-item-by-two-bounds*`; a `-pos` is right and accepted, the others are refused.
