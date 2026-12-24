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

Not located. *Read from the behaviour:* the clause is evaluated once per impl with `Self = Any`, and `self.ok` is
looked up by name on `Any`, where both instances of `Ix` have an `ok`; the one registered first is taken, whatever
`Idx` the clause is being evaluated for.

## Fix direction

Inside a member's signature of `Trait(args)`, a call of a sibling member on `self` resolves at that instance first
(the rule VERDICTS-122 Q2 gave a receiver typed by a type parameter). The test is the reproducer, run, with both
impls called.
