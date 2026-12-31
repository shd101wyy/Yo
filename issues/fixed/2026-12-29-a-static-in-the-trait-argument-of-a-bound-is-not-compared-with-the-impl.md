# A `static` in the trait argument of a bound is not compared with what the impl gives

**Severity:** S1

**Status:** fixed in v0.2.97.

A bound `S <: Give(Option(&(str, static)))` is met by a type whose impl gives a borrow of a local. The type check
matches a trait's arguments and drops their origins, and the loan-facts pass takes the member's result as the bound
spells it, `static`. So the result is used after the local is changed: a use after free.

| Where the bound stands | Program | In v0.2.96 |
| --- | --- | --- |
| the `where` of a function | `tests/origins/unsound/static-trait-argument-of-a-bound.yo` | E0923 of the tree checker |
| an `Impl(...)` parameter | `tests/origins/unsound/static-trait-argument-of-an-impl-parameter.yo` | E0923 of the tree checker |
| a supertrait | `tests/origins/unsound/static-trait-argument-of-a-supertrait.yo` | E0923 of the tree checker |
| an associated type | `tests/origins/unsound/static-trait-argument-of-an-associated-type.yo` | E0923 of the tree checker |
| an `Impl(...)` result | `issues/fixed/2026-12-29-safe-programs-that-both-borrow-checkers-accept.md`, section 3 | **accepted** |

The first four were refused only because a program must pass both checkers (`plans/backlog/LOAN_FACTS_PASS.md` §8.5, item
2a). The fifth was accepted by both.

## Root cause

`impl_bound_origin_tie` and `find_matching_generic_impl` (`src/evaluator/values/impl.yo`) compare the origins that an impl SPELLS with
the ones a bound elides. A position that the impl takes from its own type variable is not looked at: `T := Option(&str)` meets
`Option(&(str, static))`, because the two are one type without their origins.

## Fix (v0.2.97)

The loan-facts pass judges it, where it judges the ties of an impl. For each position that the bound says is `static`, `ties_of`
(`src/evaluator/loans/ties.yo`) finds the positions of the type that the impl gives it from, and each of them has to be `static`: a flow
into `static` at the call, at an `Impl(...)` (an argument, a parameter and a result) and at a `dyn(...)`. The error is E0912 for a
reference to a local and E0923 for another origin. It covers a trait with several arguments, a supertrait, an associated type
(`I <: Iterator(Item := &(str, static))`) and a bound in the `where` of an impl.

A body with an `Impl(...)` parameter knows it in turn (`_said_static`, `src/evaluator/yir-build/walk.yo`):
`get :: (fn(s : &Impl(Give(&(str, static)))) -> &(str, static))(s.give())` is right and was refused by the pass in v0.2.96.

Tests: `tests/origins/unsound/static-of-a-bound-*` and `static-trait-argument-*`; a `-pos` is right.
