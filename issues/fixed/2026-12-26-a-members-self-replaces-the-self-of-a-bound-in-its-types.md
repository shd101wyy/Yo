# A member's `Self` replaces the `Self` of a bound inside the member's types

**Severity:** S2: `check` can stop inside a generic body and accept what follows.

**Fixed:** 2026-12-26, v0.2.95.

Found 2026-12-26 by lane check-cost, comparing the errors that trials drop (`YO_DEBUG_SWALLOW=1`) between two compilers.

## Reproducer

`tests/cli-cases/check-a-bounds-self-is-not-the-members/fixture/main.yo`, cut down from `std/collections/ordered-map.yo`. Its `==` compares two `V`, and `V` has no bound, so `check` must reject it with E0634. A compiler that does not check `Eq`'s default a second time (21ed091d17) accepts it. The trial of `==` stops earlier, at the call of `get`, with an error it drops:

```text
[swallow] error[E0605]: Type mismatch for parameter "lhs":
- Expected: OrderedMap(K : …, V : …)
- Got     : K : ((== : fn(lhs : &OrderedMap(K : …, V : …), rhs : &K) -> bool, …) + Hash)
```

## Root cause

`_substitute_self_in_method_ty` (`src/evaluator/values/impl.yo`) reads a trait member for a receiver. It replaces `Self` by an entry keyed on the name and the frame level. Every instance of a trait has its own `Self` variable, and all of them have the same name and level. In the default `!=` of `Eq(OrderedMap(K, V))`, `rhs` has the type `OrderedMap(K, V)`, whose `K` is bounded by `Eq(K)`. The entry for the first `Self` also replaced the second one, so `K`'s `==` took an `OrderedMap(K, V)`.

The mistake was there before, but hidden. The intern table (`src/types/intern.yo`) spells a type argument by its id alone, without its bounds, so it returns the first instance of `OrderedMap(K, V)` it saw. The second check of a trait's defaults (`_check_defaults_as_bounded`) made a correct one first. Skipping that check for a default that has nothing to record let the wrong one in.

## Fix

A substitution can be limited to the variables it is for (`subst_limit_to`, `src/types/substitution.yo`). `_substitute_self_in_method_ty` limits it to the `Self` variables that the member's own type names, and `_check_defaults_as_bounded` to the trait's.

Tests: the CLI case above, and "an entry limited to an id leaves a bound's variable of the same name" in `tests/internal/types-compound.test.yo`.
