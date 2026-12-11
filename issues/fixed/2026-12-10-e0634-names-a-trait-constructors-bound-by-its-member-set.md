# E0634 names a trait constructor's bound by its member set

**Severity:** S3 — the error is raised at the right site, but the bound it asks for cannot be copied into a `where(...)`: a model or a person reading it has to reconstruct the trait's name, and `yo fix --generic-bounds` cannot write a bound the message cannot name.

- Filed: 2026-12-10 by lane v87-gcm3 (GENERIC_CONTRACT_MODEL GCM-3), from
  [VERDICTS-107](../plans/verdicts/VERDICTS-107-gcm3-duck-blanket.md) F10, with the GCM-3 stage 1 (`54d5b5a6c`).
- Status: fixed in GCM-3 Generation B (v0.2.88, lane v88-gcm), the PR that gives the prelude's identity impls
  their bounds (`plans/backlog/SEED_VERSION_AUTOMATION.md`, "the prelude's identity impls take their bounds",
  item 5). Test: `tests/cli-cases/check-reports-e0634-naming-a-parameterized-traits-bound`.

## Reproducer

```yo
Same :: (fn(comptime(K) : ?Sized) -> comptime(Trait))(trait(same : (fn(self : &Self, key : &K) -> bool)));
needs :: (fn(generic(Q : Type), a : &Q, b : &Q, where(Q <: Same(Q))) -> bool)(a.same(b));
via :: (fn(generic(K : Type), a : &K, b : &K) -> bool)(needs(a, b));
needs_eq :: (fn(generic(Q : Type), a : &Q, b : &Q, where(Q <: Eq(Q))) -> bool)(a == b);
via_eq :: (fn(generic(K : Type), a : &K, b : &K) -> bool)(needs_eq(a, b));
```

`yo check` on it:

```text
error[E0634]: this call needs `K <: {same}` (the callee's `Q <: {same}`), and no bound of `K` entails it (`K` declares no bound)
error[E0634]: this call needs `K <: Eq(K)` (the callee's `Q <: Eq(K)`), and no bound of `K` entails it (`K` declares no bound)
```

Two symptoms:

1. A bound whose trait a trait constructor builds (`Same(Q)`) is spelled by its member set, `{same}`, in both
   places. The expected text is `` `K <: Same(K)` (the callee's `Q <: Same(Q)`) ``.
2. The callee's bound is printed with the caller's variable: the callee wrote `Q <: Eq(Q)`, the message says
   `` the callee's `Q <: Eq(K)` ``.

## Root cause

Confirmed. Both halves of the message came from one spelling, `wanted`, built by `_gbc_spell_trait(trait_ty, t)`
with the caller's variable `t` (`src/evaluator/utils.yo`, `gbc_callee_site`):

1. A trait a constructor call mints is a `TraitT` with an empty name: the constructor's name is the written call's
   head, which the `TraitT` does not carry. `_gbc_spell_trait` found a name only for the prelude's operator traits
   (by the operator a member declares), and every other one fell back to `_gbc_trait_text`, which prints the
   member set.
2. The callee's half reused `wanted`, so the operator trait was spelled with the caller's variable (`Eq(K)`).

## Fix

The mint records the constructor's written name by trait id (`register_trait_ctor_head`, `src/expr-info.yo`, beside
`register_trait_type_args`; stamped in `evaluate_comptime_fn_call`, `src/evaluator/calls/comptime-fn.yo`).
`_gbc_applied_text` spells a parameterized trait as `Head(args)(assoc := T)` from the two tables. The caller's half
resolves each type argument through the call's environment (the callee's `Q` is the caller's `K`); the callee's half
is spelled from the callee's own binders. `yo fix --generic-bounds` writes the same applied spelling.
