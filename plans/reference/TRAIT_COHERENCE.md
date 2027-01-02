# Trait coherence: one impl of a trait per type

**Status:** DECIDED and IMPLEMENTED 2026-09-24 (Phase 2.3 of `plans/backlog/TYPE_SYSTEM_SOUNDNESS.md`;
rule 4 pulled forward from Phase 3.3 because rules 1–3 cannot be checked without it).

## Problem

Before this decision nothing rejected a second impl of a trait for a type. Registration appended
(`register_type_trait_method`), and dispatch took the first hit, so the second impl was dead code
that looked live. Measured on the v0.2.39 seed and develop `d455b6a67`
(`issues/fixed/yo-self-missing-duplicate-impl-checks.md` addendum): two `impl(P, Foo(...))` in one
module, a local re-impl of a trait an import already implements for `i32`, a user
`impl(i32, ToString(...))` against the prelude's, and an explicit impl beside a blanket impl that
covers the same type — all `check` and `compile` green, first registration wins, silently.

Yo has no overloading and no specialization; a program that states two different behaviours for
one (type, trait) pair has no meaning to give it.

## Rules

1. **Duplicate impl.** Two impls of the same trait instantiation for the same type are an error,
   wherever they are written. "Same trait instantiation" is the trait's instantiation id:
   `Eq(String)` and `Eq(str)` are different traits, so `String` may implement both.
2. **Imported impls count.** An impl already registered by an imported module — including the
   prelude — makes a local impl of the same (type, trait) a duplicate. A **negative impl** (`impl(P, !(Send))`) and a **`Drop` impl** stand in the module that
   declares the type; anywhere else they are E0641. Both take something away from every module that
   uses `P`. The declaring module, or a third one that never imports the impl, may have used `P <:
   Send` or ended the life of a `P` before an importer's impl is evaluated, so the answer would
   depend on the order of the imports. An instance of a type constructor belongs to the
   constructor's module. A type that no module declares (`i32`, a tuple, a bare `T`) has these two
   impls in the prelude alone.
3. **Overlap.** Two impls of one trait whose headers share an instance are an error, in either
   order, one of them generic or both ("Overlap" below; until v0.2.95 this covered a blanket impl
   beside a concrete one, and two generic impls only when they were the same text). There is no
   specialization: a later design that wants one must replace this rule, not work around it.
4. **Identity.** Rules 1–3 key on the trait's and the type's ids, so an id must name exactly one
   declaration. Type ids (`stable_type_id`: structs, enums, unions, traits, anonymous structs)
   carry the defining module's stem, and two modules whose stems coincide are told apart by a
   mint-owner registry (`_x2`, …). Before this they were position-only, and std had live
   collisions: `std/collections/deque.yo`'s and `array_list.yo`'s structs (both at 38:5) shared an
   id, so `Deque(T)`'s `Dispose` impl read as a second `Dispose` for `ArrayList(T)`
   (`issues/fixed/trait-ids-omit-the-module-so-two-traits-can-share-one-id.md`).
5. **An impl stands beside its trait or its type** ("Where an impl stands" below, v0.2.97; until then
   any module could hold any other impl). Every impl of a trait that rule 2 does not name stands in a
   module that declares the trait, the type, or a type argument of either; anywhere else it is E0643.

## Where an impl stands

Decided 2026-12-28 (v0.2.97). A trait impl is visible to the modules that import it
(`YO_DESIGN.impl-visibility`), but the instance of a generic function and the result of a compile-time call
are made once for the whole program. An impl in a module that declares neither the trait nor the type was seen
by some askers and not by others, and the first one's answer stayed for all. Three programs gave another answer
when two imports changed places, one of them at compile time without a message
(`issues/fixed/2026-12-28-a-compile-time-call-keeps-the-first-callers-answer-about-an-impl.md` and the two it
names). Whoever asks `P <: Tr` names `P`, `Tr` and their type arguments, so it imports the modules that declare
them; an impl that stands in one of these is seen by everyone who can ask.

- **What counts as declared here** (`type_has_a_part_in`, `src/evaluator/context.yo`): the trait; the type; the
  constructor of an instance and each of its type arguments, at any depth, also behind a pointer, a reference, an array, a
  slice, a tuple, a function type or the trait of a `Dyn`; the type arguments of the trait. So `impl(i32, TryFrom(BigNat)(…))`
  and `impl(Rc(Mine), Tr(…))` stand in the module of `BigNat` and of `Mine`.
- **What counts for nothing**: a type that no module declares (`i32`, a tuple of such, a bare `T`), and a bound.
- **`derive(P, …)`** writes impls, and falls under the same rule.
- **Two modules can each hold an impl with one instance in common**, `impl(generic(T : Type), Pair(A, T), Tr(…))` beside `A` and
  `impl(generic(T : Type), Pair(T, B), Tr(…))` beside `B`. Only a module that names both `A` and `B` can ask about `Pair(A, B)`; it imports
  both impls, and they are E0612 there (rule 3).
- **An `extern` type** is the C type it names, so each module that declares it counts. One hole stays: of two modules that declare
  the same C type, one may hold an impl that the other does not import.
- **Methods without a trait** may stand in any module, as `f64.sqrt` does in `std/math`.

This is stricter than Rust's rule, which is per package, because the reason is another one: not only that two
libraries may collide, but that an answer must not depend on the order of the imports, and that is a matter of modules. A rule can be
loosened later and not tightened.

## Overlap

Widened 2026-12-25 (v0.2.95). One rule decides which impl a member comes from: at most one impl answers.

- **Header.** An impl's header is its receiver, the trait's type arguments and the trait's value arguments. To
  compare two impls, rename their parameters apart and unify the headers (`unify_headers`,
  `src/evaluator/values/impl-header.yo`). No unifier: no type is in both. A value argument that is still open
  agrees with every value, so it may refuse and never lets a pair pass.
- **Bounds.** A pair that unifies is refused unless a `where` clause of one of them fails on the common instance.
  It fails only when no registered impl can meet it for any instance. A trait without members is no exception: only
  the markers derived from a type's structure (`Send`, `Sync`, `Runtime`, `Comptime`, …) hold without an impl. That answer can change as more modules load, so
  the claim is recorded (`_ExcludedOverlap`). When the walk of a module ends, each pair that an impl of the module may
  have joined is asked again (`judge_overlaps_to_ask`); the E0612 then stands at that impl and names the two. A bound is
  asked after the pending negative impls of the type are registered. The verdict on a program therefore depends on
  neither the order of its definitions nor the order of its imports; the place of the error does.
- **A value argument** of the receiver (`N` of `G(T, N)`) keeps two impls apart, and an impl off a type, at any depth
  of the receiver. It is read from the record of the constructor's instance (`nominal_value_args`), so a value that no
  field uses counts too.
- **Trait impls**: the whole impl conflicts.
- **Inherent impls** conflict over a member name both define, and only then. Two impls over one receiver whose bounds
  differ, neither entailing the other, may both define `m` (`std`'s `Iterator` and `Stream` combinators do). The call on
  a receiver that meets both is E0616, at the instance; a generic body is judged when it is instantiated.
- **Two bounds, one member** (2026-12-28, v0.2.96). A generic body whose parameter is bounded by two traits that both
  declare the member calls neither: `x.m()` and `T.m()` are E0616 at the body, and `(T <: A).m(x)` names one. The order
  of the bounds, like the order of the impls, is no meaning. A specialization keeps the trait the body's check found for
  each call site (`g_bound_method_sites`), so bounds of two parameters do not meet at one concrete type.
- **The bound's member before the type's own** (2027-01-02, v0.2.100). A name that goes through a type parameter means
  the member of its bound, or of a supertrait of the bound, in every instance; the type's own member of that name answers
  only through the concrete type. `T.f` keeps the trait that the body's check found (`note_trait_member_site`), and the
  read asks that trait first. Two bounds that declare the function leave it to the call.
- **The member of the instance** (2027-01-02, v0.2.100). A type may have one generic trait for several arguments, and two
  traits may have a member of one name. What asks through a trait (the vtable of a `Dyn`, a bound, `(T <: Tr).f`) gets the
  member of the impl of that trait with its arguments. Origins are no part of this, as they are none of E0612's.
  `same_trait` (`src/evaluator/types/trait-in-env.yo`) is the one place that decides it; the name alone never does.
- **A bound over the impl's own parameter** (`where(T <: Eq(T))`) is judged with the parameter substituted, wherever a
  trait predicate asks whether the impl covers a type.

## What is not a duplicate

- **Re-evaluation of the same impl.** The loader's idempotent re-evaluation, a generic impl
  re-registering per instantiation, and the LSP re-evaluating an edited module all replay the
  SAME source site; a registration from the same site is not a second impl. The LSP purges the
  registry per invalidated module, as it already does for methods and generic impls.
- **Negative impls** (`impl(T, !(Send))`) are a separate registry and conflict only with the
  positive marker (unchanged).
- **Inherent methods** have their own rule (`plans/reference/FUNCTION_OVERLOADING_POLICY.md`,
  duplicate-inherent-method rejection), which now also covers a GENERIC receiver: two blanket
  inherent impls over the same receiver pattern and the same bounds may not define one method
  name (over different bounds they may). Its diagnostic shares E0612.

## Diagnostic

E0612 (`yo explain E0612`), naming both sites:

```
error: Trait "Foo" is already implemented for type "P" (first impl: m.yo:3:9). A type implements a trait at most once (plans/reference/TRAIT_COHERENCE.md).
```

## What an `impl` may contain

Added 2026-12-25 (v0.2.95). Every argument of an `impl` after its receiver is a member `name : value`, a trait entry
`Trait(...)`, a negative impl `!(Trait)` or a clause, and the arguments of a trait entry are its members. Any other
argument, a member given twice, and a `where(...)` on an `impl` without type parameters are E0640
(`_check_impl_arguments`, `_impl_entry_trait`). Each used to be skipped, so that a trait's default ran in place of a
member written `n :: f`
(`issues/fixed/2026-12-23-an-impl-member-written-with-a-double-colon-is-dropped.md`).

## Consequences for `std/` and `src/`

Every duplicate the rule finds in the tree is fixed in the same change:

- `std/collections/hash_set.yo` registered `FromIterator` for `HashSet(T)` twice, byte-identical
  (`issues/fixed/stddoc-coll-duplicate-fromiterator-impl-on-hashset.md`); the undocumented copy is
  gone.
- `std/fmt/format.yo` had concrete `Format` impls for the eighteen numeric types AND a blanket
  `impl(generic(T), where(T <: ToString), T, Format(...))` documented as "a concrete impl above
  always wins" — specialization by registration order, exactly what rule 3 forbids. `Format` now
  requires `Self <: Display` and carries a DEFAULT `format` (width, fill, alignment and
  truncation over `to_string()`); the numeric impls keep their bodies, every other std
  `Display` type has a one-line `impl(X, Format())`, and a user type opts in the same way. This
  is Rust's model (`Display` is implemented per type). A negated bound
  (`where(T <: ToString, T <: !(Numeric))`) was considered and rejected: generic impls do not
  accept negated bounds today, and even with them a user `ToString` type could never give its own
  `Format` without overlapping the blanket.

## Where it is enforced

`src/evaluator/values/impl.yo`: the concrete-impl path calls `note_trait_impl_site`
(`src/evaluator/values/type_trait_methods.yo`, keyed by type id and trait instantiation key,
recording a canonical `path:row:col` site) and `_check_concrete_impl_coherence` (against the
registered generic impls); the generic-impl path calls `_check_generic_impl_coherence` (every impl
of the trait whose header unifies, `_impls_overlap`); inherent members go through
`_check_inherent_overlap`; and each registered impl re-asks the excluded pairs that waited for it
(`_check_excluded_overlaps`). The diagnostic is E0612. Tests: `tests/impl-overlap.test.yo` and the
`check-coherence-*` cases in `tests/cli-cases/`.
