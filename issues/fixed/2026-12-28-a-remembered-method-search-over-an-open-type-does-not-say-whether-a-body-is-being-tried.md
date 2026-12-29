# A remembered method search over an open type does not say whether a body is being tried

**Severity:** S3 — a wrong cache key inside the evaluator; no program is known that it breaks.

**Status:** fixed. An open answer is kept for the state it was found in.

## Symptom

`find_methods_from_generic_impls` (`src/evaluator/values/impl.yo`) remembers which
generic impls give a type a method. With a check mode that searches again on
every hit, a compiler that moves `trait_impl_epoch()` less often than `develop`
stops in the prelude of `yo check ./std`:

```
YO_DEBUG_TYPE_KEY_MEMO_CHECK: Slice(T).has_index: 0 candidates remembered, 3 found again (at src/evaluator/values/impl.yo:5196:5)
```

## Cause

The key holds the type, the method's name and the module that asks, and an entry
lives as long as `trait_impl_epoch()`. The search reads two more things:

- An impl's binder is bound to an open type variable only while a definition's
  body is tried, or for a question about an open pattern
  (`_abstract_bindings_ok`). So `Slice(T).has_index` with an open `T` has no
  candidate outside a trial and three inside one.
- Two struct types of an unknown constructor unify by their shape only in a trial
  (`src/evaluator/types/synthesizer.yo`).

An answer found in the one state is given in the other until the epoch moves.

## What it did

Every derived marker of every struct and enum moves the epoch, so an entry seldom
outlives the state it was made in. Where one did, it hid another bug: the clause of
`ArrayList.extend_from_slice` was evaluated outside a trial and got its answer from
inside one
(`issues/fixed/2026-12-28-an-ensures-that-calls-a-method-of-a-second-open-parameter-counts-as-none.md`).
Four small programs that ask one open type in a `requires` or a closure and again in
the body are accepted, as they should be.

## Fix

`in_def_time_trial()` and `g_open_pattern_query` are part of the key
(`_fmg_asked_from`). Test: `find_methods_from_generic_impls: the answer outside a
trial is not given inside one` in `tests/internal/type-trait-methods.test.yo`.
