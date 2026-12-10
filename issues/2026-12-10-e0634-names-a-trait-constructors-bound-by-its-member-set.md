# E0634 names a trait constructor's bound by its member set

**Severity:** S3 — the error is raised at the right site, but the bound it asks for cannot be copied into a `where(...)`: a model or a person reading it has to reconstruct the trait's name, and `yo fix --generic-bounds` cannot write a bound the message cannot name.

- Filed: 2026-12-10 by lane v87-gcm3 (GENERIC_CONTRACT_MODEL GCM-3), from
  [VERDICTS-107](../plans/verdicts/VERDICTS-107-gcm3-duck-blanket.md) F10, with the GCM-3 stage 1 (`54d5b5a6c`).
- Status: open. GCM-3 Generation B (v0.2.88) makes this the message for a body that takes `Equivalent(K)` or
  `Comparable(K)` without `Eq(K)` or `Ord(K)`, so it is fixed in or before that PR
  (`plans/backlog/SEED_VERSION_AUTOMATION.md`, "the prelude's identity impls take their bounds", item 5).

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

To confirm. The callee site (`gbc_callee_site`, `src/evaluator/utils.yo`) spells the bound after substituting the
callee's binders by the caller's types, so the callee half shows `Eq(K)`. The applied trait it spells is a
`TraitT` with an empty name (a trait constructor's instance carries no name of its own), and `_gbc_trait_text`
prints such a trait as `{` its field labels `}`; `_gbc_spell_trait` finds a name for the prelude's operator traits
(`Eq`, `Ord`) but not for a user trait constructor. Fix sketch: spell the bound from the callee's written `where`
expression (its AST), substituting only the receiver variable for the caller half.
