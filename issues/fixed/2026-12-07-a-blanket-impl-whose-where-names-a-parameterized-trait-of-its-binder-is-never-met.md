# A blanket impl whose `where` names a parameterized trait of its binder is never met

**Severity:** S2 — a valid blanket impl is never selected, so every use of the trait it provides is rejected (E0602); the workaround is to drop the bound, which leaves the body's use of `T.(==)` unbounded (a missing-bound site under GENERIC_CONTRACT_MODEL).

- Filed: 2026-12-07 by lane v86-p2 (STD_RUST_ALIGNMENT P-2, the `Borrow` group), with the v0.2.84 seed and with a stage 1 of develop `d52db8f1b` plus the regex group (same result).
- Status: fixed 2026-12-10 by GCM-3 (branch `v0287/gcm3`, v0.2.87). The prelude's `Equivalent` and `Comparable`
  identity impls are `duck(T)` until `SEED_VERSION` carries the fix (the v0.2.86 seed still judges the bounded
  identity never met), then take `where(T <: Eq(T))` and `where(T <: Ord(T))`
  (`plans/backlog/SEED_VERSION_AUTOMATION.md`).

## Reproducer

```yo
{ assert } :: import("std/assert");
Same :: (fn(comptime(K) : ?Sized) -> comptime(Trait))(
  trait(same : (fn(self : &Self, key : &K) -> bool))
);
impl(generic(T : Type), where(T <: Eq(T)), T, Same(T)(same : ((self, key) -> T.(==)(self, key))));
check :: (fn(generic(Q : Type), a : &Q, b : &Q, where(Q <: Same(Q))) -> bool)(a.same(b));
main :: (fn() -> unit)({
  assert(check(&i64(5), &i64(5)), "i64 is Same(i64)");
});
export(main);
```

```
error[E0602]: Type i64 does not implement required trait (same : fn(self : &Self, key : &i64) -> bool).
```

## What is known

- `where(T <: Hash)` or `where(T <: Clone)` on the same blanket works: the bound is judged and met for `i64`, and
  correctly not met for a type without the trait. Every parameterized bound naming the binder fails:
  `where(T <: Eq(T))`, `where(T <: Ord(T))`, `where(T <: (Eq(T), Hash))`.
- Without the `where`, the blanket is selected and the body evaluates per instantiation.
- Related, not the same: `issues/fixed/2026-11-19-a-blanket-over-a-reference-whose-where-mentions-its-binder-is-never-judged-at-dispatch.md`
  (a blanket over `&T`, where the clause is never judged at all and the impl answers too often).

## Root cause

A `where` clause of a generic impl is stored as a trait value built while the impl's binders are still type
variables, so `Eq(T)` is a trait instance with an id specific to the binder `T`. `try_match_generic_impl`
(`src/evaluator/values/impl.yo`) judged the clause by that id after matching the receiver: no type implements the
binder-specific `Eq(T)`, so `i64 <: Eq(T)` was asked and never met, instead of `i64 <: Eq(i64)`.

## Fix

When the stored clause mentions the impl's own binders and the id check fails, `_param_clause_holds` judges it with
the matched bindings substituted: an impl of the same base trait for the bound type, concrete or generic, whose
members agree with the substituted clause's (as `_trait_instances_agree` judges a generic impl's own trait against a
concrete instance), recursion-bounded. Test: `tests/where-clause-fn-inference.test.yo`, "a blanket impl's where over
a parameterized trait of its own binder" (fails before: E0602 on `_pw_check(&i64(5), &i64(5))`).

## Fix sketch (as filed)

Substitute the matched receiver for the impl's binders in each `where` clause before judging it (the same
substitution the trait argument `Same(T)` → `Same(i64)` already gets). A test: the reproducer above as a language
test, and the prelude's `Equivalent`/`Comparable` identity impls regain `where(T <: Eq(T))` / `where(T <: Ord(T))`.
