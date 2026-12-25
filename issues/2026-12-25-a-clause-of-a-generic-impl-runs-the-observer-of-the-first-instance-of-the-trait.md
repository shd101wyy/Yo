# A clause of a generic impl runs the observer of the first instance of the trait

**Severity:** S1: a contract check that must fail passes, or one that must pass fails, with no diagnostic: the clause calls another instance's observer.

**Status:** OPEN. Found 2026-12-25 while testing
[the concrete case](fixed/2026-12-24-a-trait-clause-that-calls-a-sibling-member-resolves-it-at-another-instance-of-the-trait.md).
The published v0.2.93 has it too.

## Reproducer

`issues/repros/2026-12-25-a-clause-of-a-generic-impl-runs-the-observer-of-the-first-instance-of-the-trait.yo`:

```yo
{ println } :: import("std/fmt");
Gate :: (fn(comptime(Idx) : Type) -> comptime(Trait))(
  trait(
    (open : (fn(self : &Self) -> bool)) ?= (self -> true),
    pass : (fn(self : &Self, idx : Idx, requires(self.open(), "the gate is closed")) -> i32)
  )
);
P :: (fn(comptime(T) : Type) -> comptime(Type))(struct(a : T, n : i32));
impl(generic(T : Type), P(T), Gate(usize)(pass : (fn(self : &Self, idx : usize) -> i32)(self.n)));
impl(generic(T : Type), P(T), Gate(bool)(open : (fn(self : &Self) -> bool)(self.n > i32(100)), pass : (fn(self : &Self, idx : bool) -> i32)(i32(0))));
main :: (fn() -> unit)({
  a := P(u8)(a : u8(1), n : i32(7));
  println(a.pass(true));
});
export(main);
```

`Gate(bool)`'s gate is closed for `n = 7`, so `a.pass(true)` must stop with "the gate is closed". It prints `0`: the
clause called `Gate(usize)`'s default `open`, which answers `true`. With the two impls swapped, `a.pass(usize(0))`,
whose gate is open, stops instead.

## When it happens

- The two impls are generic (`P(T)`). The same program over a concrete `P` is right.
- The observers have one signature. Where the trait's argument is in the observer's parameters, as in
  `has_index(self, idx : &Idx)`, the argument chooses and the generic impls are right
  (`tests/trait-instance-member.test.yo`, "the impls are generic"). So `Index`'s own clause is not affected.

## Where to look

A clause's call on `Self` takes its candidates from the trait that declares the clause (`_clause_traits_of_self`,
`src/evaluator/calls/function.yo`). That holds in a concrete impl; in a generic one the first registered instance
answers. Which step loses the trait has not been traced.
