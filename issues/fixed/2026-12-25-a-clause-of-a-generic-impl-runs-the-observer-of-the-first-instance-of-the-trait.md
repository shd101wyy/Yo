# Two generic impls of one trait: a member with one signature is the first instance's, whichever is named

**Severity:** S1: another impl's member runs, with no diagnostic. In a clause, a contract check that must fail passes, or one that must pass fails.

**Status:** FIXED (v0.2.94). Found 2026-12-25 while testing
[the concrete case](2026-12-24-a-trait-clause-that-calls-a-sibling-member-resolves-it-at-another-instance-of-the-trait.md).
The published v0.2.93 has the first case too; the others were run on a compiler of develop 36aba70446's line.

## Reproducers

The trait and the impls are the same in all five:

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

| Case | Call | Expected | Before the fix |
| --- | --- | --- | --- |
| An inherited clause | `a.pass(true)` | stops: "the gate is closed" | prints `0` |
| The instance named | `(P(u8) <: Gate(bool)).open(&a)` | `false` | `true` |
| A bound | `x.open()` in a function with `where(X <: Gate(bool))` | `false` | `true` |
| No instance named | `a.open()` | E0616 | `true` |
| A bound no impl meets | `x.open()` in a function with `where(X <: Gate(i32))` | E0602 | `true` |

With the two impls swapped, the instance that is wrong is the other one. The first case is
`issues/repros/2026-12-25-a-clause-of-a-generic-impl-runs-the-observer-of-the-first-instance-of-the-trait.yo`.

## When it happens

- The two impls are generic (`P(T)`). Over a concrete `P` all five are as expected.
- The members have one signature. Where the trait's argument is in the member's parameters, as in
  `has_index(self, idx : &Idx)`, the argument chooses and the generic impls are right
  (`tests/trait-instance-member.test.yo`, "the impls are generic"). So `Index`'s own clause is not affected.

## Root cause

A trait's constructor mints one `TraitT` with its own id for each instance (`Gate(bool)`, `Gate(usize)`). A concrete
impl registers its members under the instance's id. The generic-impl registry is keyed by the constructor
(`get_base_trait_key`), so that `Gate(T)` and `Gate(bool)` share a bucket, and a member found there (`MethodCandidate`,
`src/evaluator/values/impl.yo`) carried the constructor's id as its `source_trait_id`:

- The clause and the bound ask for the instance's id. No candidate had it, and the first one was taken.
- `(R <: Tr(A)).m` compared constructors, which every candidate satisfied.
- The ambiguity rule (E0616) saw one trait, so the call was not ambiguous.
- `find_matching_generic_impl`, which decides whether a bound is met, matched the receiver and never the trait's
  arguments, so an impl of `Gate(bool)` met `Gate(i32)`.

## Fix

- `trait_instance_key` (`src/types/type-key.yo`) names an instance by its constructor, its type arguments and its value
  arguments (`Tag(usize(3))`). It is empty while an argument is open. The constructor's mint records the key's trait id
  (`register_trait_instance`).
- A candidate carries the id of the instance its impl names. When the trait's argument is the impl's binder
  (`Conv(T)`), it carries the bound instance's key, and `candidate_trait_id` looks the id up where it is read.
- `find_matching_generic_impl` refuses an impl of another instance, and `candidate_of_trait` answers
  `(R <: Tr(A)).m`.
- A bound `Gate(I)` over the function's own parameter names its instance in each specialization
  (`_trait_id_in_env`, `src/evaluator/calls/function.yo`).
- An impl's value parameter is bound in the trait's arguments as the match bound it: `N` in `Eq(Self)` over
  `Array(T, N)`, in `[Array(T, N)]`, and as `Tag(N)`. `Self` is the matched receiver. An argument that still names an
  unbound value parameter is open (`type_mentions_open_parameter`), as `Wrap(Grid(T, N))` is for a nominal `Grid`:
  any instance answers for it.

A value argument that is no scalar (a struct, a function) is recorded as open, and two such instances are not told
apart. Two generic impls that differ only there are refused as duplicates (E0612,
`issues/fixed/2026-12-25-two-generic-impls-of-a-trait-are-duplicates-when-no-member-mentions-the-argument.md`).

## Tests

- `tests/generic-trait-instance.test.yo`: the five cases, each beside its concrete form; an impl whose trait argument is
  its binder; value and `unit` arguments; an impl's value parameter in each position, where `Array(u8, 4)` must not
  answer for `Array(u8, 5)`; and the argument in the member's parameters as a control.
- `tests/cli-cases/a-trait-clause-checks-its-own-instance`, mode `generic`: the program stops with
  `requires failed: self.open(): the gate is closed`.
