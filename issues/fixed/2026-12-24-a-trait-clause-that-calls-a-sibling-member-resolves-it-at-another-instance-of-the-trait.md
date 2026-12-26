# A trait clause that calls a sibling member resolves it at another instance of the trait

**Severity:** S2: a type that implements one generic trait at two arguments cannot inherit a clause that calls a member of that trait. It blocks `Index` stating its bound (the ruling in `issues/fixed/2026-12-24-a-list-index-check-is-a-panic-and-no-step-proves-it.md`), because `JsonValue` implements `Index(String)` and `Index(usize)`.

Found 2026-12-24 while probing that ruling, with a tree compiler of the v0.2.94 line (`v0294/coalescing`).

## Reproducer

`issues/repros/2026-12-24-a-trait-clause-that-calls-a-sibling-member-resolves-it-at-another-instance-of-the-trait.yo`:
the trait `Ix(Idx)` has a defaulted observer `ok(self, idx : &Idx)` and a member `at` with `requires(self.ok(&idx))`;
`Any` implements `Ix(bool)` and `Ix(usize)`.

```text
$ yo check <the reproducer>
error[E0601]: Cannot unify incompatible types: "bool" and "usize"
5 |     at : (fn(self : &Self, idx : Idx, requires(self.ok(&idx))) -> i32)
  |                                                         ^^^
```

With one of the two impls removed the file checks, compiles and runs, and the inherited `requires` fires.

## Root cause

While `impl(Any, Ix(usize)(…))` was evaluated, `Ix(usize)`'s own `ok` was not registered yet: a member is registered
when it is evaluated, and a default after the members the impl writes. The lookup of `self.ok` found `Ix(bool)`'s
member, a hit, and only a lookup with no hit asked the impl being evaluated for its member. So it was not one
candidate of two: it was the only one.

Three more programs had the same cause or its neighbour:

- a member's *body* that calls the sibling (`self.ok(&idx)` in `at`), the same E0601;
- the sibling written below the member that calls it;
- two instances whose observers have one signature (`ready(self)`, without the index): both were found and the call
  was E0616, though the clause belongs to one of them.

## Fix

- A lookup that finds the member at other instances of the trait being implemented also asks the impl in flight, which
  evaluates its member, or its default, at that point (`in_flight_instance_members`, `src/evaluator/values/impl.yo`).
  The arguments then choose, as they do between two registered instances.
- The scope of a trait member's clause records the trait that declares it. A call on `Self` inside the clause takes
  its candidates from that trait and its supertraits (`_clause_traits_of_self`, `src/evaluator/calls/function.yo`).
- The same step answers `(Self <: Ix(Idx)).ok(self, &idx)` in a clause, whose C did not compile
  ([its issue](2026-12-24-an-explicit-dispatch-call-in-an-inherited-trait-clause-emits-c-that-does-not-compile.md)).

Two *generic* impls whose observers have one signature had the same defect
([its record](2026-12-25-a-clause-of-a-generic-impl-runs-the-observer-of-the-first-instance-of-the-trait.md)).

Test: `tests/trait-instance-member.test.yo`.
