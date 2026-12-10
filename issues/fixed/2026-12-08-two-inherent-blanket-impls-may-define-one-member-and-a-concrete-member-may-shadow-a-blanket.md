# Two inherent blanket impls may define one member, and a concrete inherent member may shadow a covering blanket's

**Severity:** S2 — a call of a member that two inherent blanket impls define, or that a concrete inherent impl and a covering blanket both define, runs whichever registered first; a generic body checked against one of them is instantiated with the other.

**Found:** 2026-12-08, by the blanket-impl verdict for GCM-2 (`~/Workspace/Yo-wt/v0273/fable/BLANKET_IMPL_BOUNDS.md` §3, probes 2 and 3), filed by lane v86-gcm2c. **Status:** FIXED (GCM-3, v0.2.87, lane v87-gcm3), together with E0634 becoming an error (`plans/backlog/GENERIC_CONTRACT_MODEL.md`).

## Reproducer

`issues/repros/2026-12-08-inherent-blanket-impl-overlap.yo` checked clean before the fix:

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

## The verdict's rule

- (a) two inherent blanket impls with a bare-type-variable receiver may not define one member name,
  whatever their bounds;
- (b) an inherent member on a concrete type that an inherent blanket impl covers, with the
  blanket's member name, is E0612 in either registration order;
- (c) an inherent blanket impl may not define a member name that one of its own `where` traits (or
  their supertraits) declares.

std is clean under all three (the seven bare-`T` batteries of `std/prelude.yo` define 64 distinct
names, none defined elsewhere). Until the fix, the generic-bounds check reported a member two
blanket impls provide as ambiguous (E0634, `verdict=ambiguous`).

## Fix

Rule (a) was narrowed when it was built (the coordinator's ruling, 2026-12-10, amending the
verdict's §3): std is not clean under it as written. `std/async/stream.yo` is an inherent blanket
impl over `S <: Stream` that defines `map`, `filter`, `take` and the rest, beside the prelude's over
`I <: Iterator`; the verdict counted only `std/prelude.yo`. As built:

- (a) two inherent blanket impls over a bare type variable may define one member name only when
  neither impl's bounds entail the other's; identical or entailing bounds are E0612 at
  registration. A receiver that meets two unrelated bounds makes the call ambiguous, and that is an
  error at the use, never the impl registered first: a concrete `x.m()` is E0616 naming both impls
  (`_select_matching_overload` in `src/evaluator/calls/function.yo`, through
  `inherent_blanket_providers`), and a generic body whose bounds entail both is E0634 `ambiguous`.
  Moving `Stream`'s combinators to a `StreamExt` trait would restore registration-time coherence
  (`plans/backlog/STD_RUST_ALIGNMENT.md` row 15).
- (b) and (c) as the verdict states.

`_check_inherent_blanket_coherence` (`src/evaluator/values/impl.yo`) takes over the inherent
branch of `_check_generic_impl_coherence` for a bare-type-variable receiver: (c) a member one of
the impl's own `where` traits on its receiver, or their supertraits, declares
(`gbc_bound_providing`); (a) a member another inherent blanket impl over a bare type variable
defines, with bounds that entail its own or that its own entail (`_inherent_blanket_overlapping`,
`_bounds_entail_all`); (b) a registered concrete inherent member of that name whose receiver the
impl matches (`try_match_generic_impl`). The other order of (b) is
`_check_concrete_inherent_coherence`, at each concrete inherent member (`_c3_eval_colon_pair`),
which also records the member (`g_concrete_inherent_members`, owner-purged with the concrete trait
impls). As with rule 3 of `plans/reference/TRAIT_COHERENCE.md`, whether a type is covered is judged
with the trait impls registered at that point.

Tests (cli-cases): `check-rejects-two-inherent-blanket-impls-whose-bounds-entail` and
`check-duplicate-blanket-inherent-method` (a, at registration);
`check-reports-a-call-two-inherent-blanket-impls-supply` and
`check-reports-map-on-a-type-that-is-both-iterator-and-stream` (a, E0616 at the call);
`check-reports-e0634-a-member-two-inherent-blanket-impls-supply` (a, E0634 in a generic body);
`check-rejects-a-concrete-inherent-member-a-blanket-impl-covers` and
`check-rejects-a-blanket-impl-covering-a-concrete-inherent-member` (b, both orders);
`check-rejects-an-inherent-blanket-member-its-bound-declares` (c, through a supertrait).
