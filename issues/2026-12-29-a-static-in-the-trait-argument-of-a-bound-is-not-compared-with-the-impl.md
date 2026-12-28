# A `static` in the trait argument of a bound is not compared with what the impl gives

**Severity:** S1

A bound `S <: Give(Option(&(str, static)))` is met by a type whose impl gives a borrow of a local. The type check
matches a trait's arguments and drops their origins, and the loan-facts pass takes the member's result as the bound
spells it, `static`. So the result is used after the local is changed: a use after free.

| Where the bound stands | Program | In v0.2.96 |
| --- | --- | --- |
| the `where` of a function | `tests/origins/unsound/static-trait-argument-of-a-bound.yo` | E0923 of the tree checker |
| an `Impl(...)` parameter | `tests/origins/unsound/static-trait-argument-of-an-impl-parameter.yo` | E0923 of the tree checker |
| a supertrait | `tests/origins/unsound/static-trait-argument-of-a-supertrait.yo` | E0923 of the tree checker |
| an associated type | `tests/origins/unsound/static-trait-argument-of-an-associated-type.yo` | E0923 of the tree checker |
| an `Impl(...)` result | `issues/2026-12-29-safe-programs-that-both-borrow-checkers-accept.md`, section 3 | **accepted** |

The first four are refused because a program must pass both checkers (`plans/backlog/LOAN_FACTS_PASS.md` §8.5, item
2a); the pass alone accepts them. The fifth is accepted by both.

## Root cause and direction

`impl_bound_origin_tie` and `find_matching_generic_impl` (`src/evaluator/values/impl.yo`) compare the origins that an
impl SPELLS with the ones a bound elides (`_o7b_impl_tie`). They do not look at a position that the impl takes from
its own type variable: `T := Option(&str)` meets `Option(&(str, static))` because the two are one type without their
origins. Every place that asks whether a type meets a bound goes through these two functions, so one check there
covers all five: where the bound says `static`, what the impl's variable is bound to must be `static`. The
tester's list has more places of the same family, all refused by the tree checker: the `where` of an impl, a constructor
that takes the bounded value, a declared origin in place of `static`, a default member under such a supertrait, and a
bound on a type constructor's parameter.
