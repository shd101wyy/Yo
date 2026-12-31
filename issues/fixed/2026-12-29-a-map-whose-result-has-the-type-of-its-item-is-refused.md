# A `map` whose result has the type of its item is refused

**Severity:** S2: right programs are refused, which v0.2.95 accepts.

v0.2.96 refuses `next` of `map` and of `filter_map` in std, for a user's call, when the item and the result of the function
borrow under one origin's name: `l.into_iter().map(h => h)` over an `ArrayList(H(x))`, the same in a `for`,
`filter_map(h => Option(H(x)).Some(h))`, and `ps.iter().enumerate().map(t => (t.0, &t.1.name))`.

```text
error[E0923]: This makes what `I` may hold and what `B` may hold one origin
  --> std/prelude.yo:12516:13
```

## Root cause

Two places of the loan-facts pass took two type variables of an instance for one, because what they are bound to in the
instance has one origin's name (`I := ArrayListIntoIter(H(x))`, `B := H(x)`):

1. **A field's positions** (`_match_arguments`, `src/evaluator/loans/relate.yo`). Which argument of `IterMap(I, B, F)` the
   field `_inner : I` holds was told by the shape alone. The `H(x)` inside of `I` has the shape of `B`, so the lend of
   `self._inner` made the origins of `I` and of `B` equal.
2. **The bound of a closure in a field** (`_definition_closure_sig`, `src/evaluator/yir-build/calls.yo`). The call
   `self._f(item)` was read with the instance's signature, `FnMut(item : H(x)) -> H(x)`, where the definition says
   `FnMut(item : A) -> B`. One name in both, so the result held what the item holds, which is `I`'s and not `B`'s. Only a
   closure that is a parameter itself was read by the definition.

## Fix (v0.2.97)

What the body then knows, that an item can come to be in a `B`, every call makes true
(`2026-12-29-a-call-by-a-trait-does-not-make-the-ties-of-the-impl-true.md`).


1. A field that the constructor writes as one of its parameters holds what that argument does, and nothing of another
   argument of the same shape. In an instance the fields are substituted and do not say it any more, so the walk compares
   them with the constructor's instance over type variables (`ctor_over_variables`, `_with_arguments`), and each part is
   known by the index of the parameter that is written there (`_Node.argument`).
2. The bound is read off the definition's type of the place, through its steps, as a function value's already was
   (`_written_place`).

Tests: seven programs of `tests/origins/unsound` (`map-of-items-to-their-own-type`, `for-over-a-map-of-items-to-their-own-type`,
`filter-map-of-items-to-their-own-type`, `map-of-pairs-to-a-part-of-the-item`; a `-pos` is right and accepted, the
others are use after free and refused), and `tests/internal/loans-relate.test.yo`, "a field that is a type variable holds
what the argument of that variable does".
