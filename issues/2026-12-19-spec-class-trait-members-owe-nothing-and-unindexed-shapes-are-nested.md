# A trait member is classed `trait` whatever its trait method carries, and a function the name index misses is `nested`

**Severity:** S2. D11a's written-spec rule (`plans/backlog/DEFAULT_ON_VERIFICATION.md` §2.4 items 2 and 3) owes a
contract to a trait method once (its `impl` methods and defaults inherit it), and a closure or a function bound
inside a body owes nothing. The S6a classifier (`_spec_class_by_place`, `src/verifier/driver.yo`) does neither
distinction: every member of a `trait(...)` and of an `impl(T, Trait(...))` is classed `trait` (owes nothing),
whether or not the trait method carries an `ensures` or a law names it; and a function the module's name index
does not read (a `:=`-bound function literal, an arrow `impl` member, an operator member, a `?=` default) is
classed `nested` by row absence, so it owes nothing either. The cheapest way to add a function that owes nothing
is a trait member or an unindexed literal. Measured on the m2 census: `std` 559 `trait`, 7 `nested`; `src` 32
`trait`. Found by the GLM-5.4 review of S6a
(`~/Workspace/Yo-wt/v0273/reviews/GLM-S6A-REVIEW-2026-12-18.md` S2-3, S3-1). Deferred from S6a as a design change
beyond a small edit; the plan now says both rules are unbuilt there (§2.4 item 2 "Its trait", item 3, S6a row).

**2026-12-31:** not run; no program shows a counting rule. `_spec_class_by_place` is still in `src/verifier/driver.yo`.

## Reproducer

```yo
Owed :: trait(
  value : (fn(self : &Self) -> i64)
);
impl(i64, Owed(value : (fn(self : &Self) -> i64)(self.*)));
export(Owed);
```

`yo verify` reports the member `by trait` (owes nothing) though `Owed.value` has no `ensures` and no law names
it. For the second rule, a module-level `greet := (fn(x : i64) -> (r : i64))({ (r : i64) = x; r })();` is
classed `nested` (the name index reads only `name :: (fn…)(…)`, `trait(m : …)`, `impl(…)` and trait defaults),
so it owes nothing.

## Root cause

`_spec_name_index` (`src/verifier/driver.yo`) records a function's `SpecName` by row for four shapes only; a row
it does not know is `entry.is_none()`, and `_spec_class_by_place` returns `nested` for that. The index records
the trait membership (`kind == "trait"`) but not whether the trait method carries a contract: the trait's
`ensures` live in `trait_method_requires`/`trait_method_ensures` (`src/evaluator/values/type-trait-methods.yo`),
keyed by the trait's stable id and member label, which the driver cannot derive from a report's `func_id`; the
language has no trait-law form (`law(...)` takes a fn-type).

## Fix (not in S6a)

Class a trait member `trait` only when its trait method's contract list is non-empty or a law of that trait
names it (record `(func_id -> (trait_id, label))` in `src/evaluator/values/impl.yo` at registration, as
`g_observer_impl_fns` does, and read `trait_method_ensures` in the driver); add an `unindexed` class that owes
like `unspecified`, recorded by a scope-aware top-level walk over the other module-level literal shapes, and
class `nested` only for a row inside a function body. Both need a census before and after and a regenerated
baseline; S6c owns them.
