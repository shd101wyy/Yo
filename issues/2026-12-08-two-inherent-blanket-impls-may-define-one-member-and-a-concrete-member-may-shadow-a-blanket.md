# Two inherent blanket impls may define one member, and a concrete inherent member may shadow a covering blanket's

**Severity:** S2 — a call of a member that two inherent blanket impls define, or that a concrete inherent impl and a covering blanket both define, runs whichever registered first; a generic body checked against one of them is instantiated with the other.

**Found:** 2026-12-08, by the blanket-impl verdict for GCM-2 (`~/Workspace/Yo-wt/v0273/fable/BLANKET_IMPL_BOUNDS.md` §3, probes 2 and 3), filed by lane v86-gcm2c. **Status:** OPEN; the fix is owed before GCM-3 makes E0634 an error (`plans/backlog/GENERIC_CONTRACT_MODEL.md`).

## Reproducer

`issues/repros/2026-12-08-inherent-blanket-impl-overlap.yo` checks clean:

```bash
yo check issues/repros/2026-12-08-inherent-blanket-impl-overlap.yo
```

- `impl(generic(T), where(T <: _A), T, m : ... -> usize)` and `impl(generic(T), where(T <: _B), T, m : ... -> bool)`
  are both accepted; for `P`, which implements `_A` and `_B`, `p.m()` and `via_b(&p)` (whose body is
  typed with the `bool` member) call the first-registered `usize` member.
- `impl(P, k : ... -> bool)` beside the blanket `k : ... -> usize` over `_A` raises no E0612;
  `via_a(&p)` fails inside the instantiation with E0601 ("in `via_a` with T = P"), the
  post-instantiation error the contract model exists to remove. With equal signatures the
  concrete member silently replaces the blanket's.

## Root cause

`_check_generic_impl_coherence` (`src/evaluator/values/impl.yo`) lets inherent blanket impls over
different bounds define the same member ("blanket impls over different bounds stay legal"), and
the inherent analogue of `plans/reference/TRAIT_COHERENCE.md` rule 3 (a concrete impl under a
covering blanket) is not checked. Trait impls are coherent (two blanket impls of one trait for a
bare `T` are E0612), inherent ones are not. Since GCM-2 a member of an inherent blanket impl the
declared bounds entail is a bound use, so the overlap is now a hole in the model.

## Fix (the verdict's rule)

- (a) two inherent blanket impls with a bare-type-variable receiver may not define one member name,
  whatever their bounds;
- (b) an inherent member on a concrete type that an inherent blanket impl covers, with the
  blanket's member name, is E0612 in either registration order;
- (c) an inherent blanket impl may not define a member name that one of its own `where` traits (or
  their supertraits) declares.

std is clean under all three (the seven bare-`T` batteries of `std/prelude.yo` define 64 distinct
names, none defined elsewhere). Until the fix, the generic-bounds check reports a member two
blanket impls provide as ambiguous (E0634, `verdict=ambiguous`). The regression test goes in with
the fix: a cli-case per rule for the E0612 text, and the reproducer's three calls.
