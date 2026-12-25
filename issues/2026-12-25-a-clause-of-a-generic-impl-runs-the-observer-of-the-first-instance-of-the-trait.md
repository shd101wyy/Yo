# Two generic impls of one trait: a member with one signature is the first instance's, whichever is named

**Severity:** S1: another impl's member runs, with no diagnostic. In a clause, a contract check that must fail passes, or one that must pass fails.

**Status:** OPEN. Found 2026-12-25 while testing
[the concrete case](fixed/2026-12-24-a-trait-clause-that-calls-a-sibling-member-resolves-it-at-another-instance-of-the-trait.md).
The published v0.2.93 has the first case too; the others were run on a compiler of develop 36aba70446's line.

## Reproducers

The trait and the impls are the same in all four:

```yo
Gate :: (fn(comptime(Idx) : Type) -> comptime(Trait))(
  trait(
    (open : (fn(self : &Self) -> bool)) ?= (self -> true),
    pass : (fn(self : &Self, idx : Idx, requires(self.open(), "the gate is closed")) -> i32)
  )
);
P :: (fn(comptime(T) : Type) -> comptime(Type))(struct(a : T, n : i32));
impl(generic(T : Type), P(T), Gate(usize)(pass : (fn(self : &Self, idx : usize) -> i32)(self.n)));
impl(
  generic(T : Type),
  P(T),
  Gate(bool)(
    open : (fn(self : &Self) -> bool)(self.n > i32(100)),
    pass : (fn(self : &Self, idx : bool) -> i32)(i32(0))
  )
);
```

With `a := P(u8)(a : u8(1), n : i32(7))`, `Gate(bool)`'s `open` answers `false`:

| Case | Call | Expected | Today |
| --- | --- | --- | --- |
| An inherited clause | `a.pass(true)` | stops: "the gate is closed" | prints `0` |
| The instance named | `(P(u8) <: Gate(bool)).open(&a)` | `false` | `true` |
| A bound | `x.open()` in a function with `where(X <: Gate(bool))` | `false` | `true` |
| No instance named | `a.open()` | E0616 | `true` |

With the two impls swapped, the instance that is wrong is the other one. The first case is
`issues/repros/2026-12-25-a-clause-of-a-generic-impl-runs-the-observer-of-the-first-instance-of-the-trait.yo`.

## When it happens

- The two impls are generic (`P(T)`). Over a concrete `P` all four are as expected.
- The members have one signature. Where the trait's argument is in the member's parameters, as in
  `has_index(self, idx : &Idx)`, the argument chooses and the generic impls are right
  (`tests/trait-instance-member.test.yo`, "the impls are generic"). So `Index`'s own clause is not affected.

## Where to look

Read in the source, not yet proven by a build: a method found in a generic impl (`MethodCandidate`,
`src/evaluator/values/impl.yo`) carries the id of the trait's constructor (`get_base_trait_key`), so `Gate(bool)`'s and
`Gate(usize)`'s `open` have one `source_trait_id`. The clause and the bound filter by the id of the instance
(`methods_of_traits`, `src/env.yo`), which matches none, and then take all candidates. The named instance filters by
the constructor (`src/evaluator/exprs/property-access.yo`), which matches both.
