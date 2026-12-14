# A `_` binder in a per-step clause is read as every `_` pattern of its predicate

**Severity:** S2 — a valid clause such as `yields(c, (_, v) => match(v, .Some(_) => true, .None => false))` is rejected: the wildcard pattern is rewritten into a read of the resume's argument.

## Reproducer

`issues/repros/2026-12-14-a-wildcard-clause-binder-captures-the-predicates-wildcards.yo`, measured with the stage 1 of `af3b55683`:

```text
error[E0609]: Match patterns must be compile-time known values. "(__yo_cv_oarg.(*))" is a runtime value.
  |
4 | pick :: (fn(ensures(yields(c, (_, v) => match(v, .Some(_) => true, .None => false)))) -> (c : Impl(Coroutine(ArrayList(u8))(Yield := Option(i64), Return := unit))))(
  |                                                        ^
```

## Root cause

`_` is accepted as a clause binder (VERDICTS-118 F17), but `evaluate_yields` and `splice_yields_checks` (`src/evaluator/builtins/gen.yo`) took its token text as the binder's name. The splice then substituted every atom `_` of the predicate (`_subst_coro_arg`, and `contract_rename_names_fresh` for the second binder), patterns included, and the E0948 rules counted each `_` as a read of the argument. A wildcard binder names nothing.

## Fix

`_binder_name` gives a `_` binder the empty name at each site that reads a binder's name (the read rules in `evaluate_yields`, and the `gen` and `coro` splices), so nothing in the predicate is read as it.

## Tests

- `tests/coroutines.test.yo`, "a _ binder leaves the predicate's wildcards alone (CV-1a)": a `Copy` and an owned argument. The file does not compile before the fix; the test passes after.
