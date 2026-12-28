# Should a package declare its public modules, and may a library write an impl for a type and a trait it does not own?

**Kind:** design question — an open decision, not a defect.

Touches: YO_DESIGN.impl-visibility, MEMBER_VISIBILITY.underscore-private, BUILD_AND_DEPENDENCY_SYSTEM_REDESIGN.deps-in-manifest

**Status:** question 2 is DECIDED (2026-12-28, v0.2.97, `TRAIT_COHERENCE.impl-module`), stricter than recommended below: the unit is the module, not the package, and the root package is no exception. The reason was another one than colliding libraries. An impl in a third module made an answer depend on which import was evaluated first, inside one package too (`plans/reference/TRAIT_COHERENCE.md`, "Where an impl stands"). A rule can be loosened later and not tightened; the count was one impl in std and one in `src/`. **Question 1, public modules, stays OPEN** — surfaced 2026-12-16 by the language-feature gap audit (`~/Workspace/Yo-wt/v0273/fable/AUDIT-2026-12-16-language-feature-gaps.md` §3 and §5, candidate N2). The audit ranks it second of ten and recommends deciding it in 0.3.x and landing it before the package registry opens (`plans/backlog/PACKAGE_MANAGER_DISTRIBUTION.md`, lane F, is silent on it).

## The question

Two rules, both keyed on "the package that declares it", a notion `yo.toml` already gives:

1. **Public modules.** Which modules of a dependency may another package import? Today every `export` of every module of a dependency is its API.
2. **Orphan rule.** May a library package write `impl(T, Tr(…))` when it declares neither `T` nor `Tr`? Today any module may.

## Current position, and where it is anchored

- Imports: `import("dep/...")` reaches any module of a dependency (`pack/context.md` ~line 532, "`import("dep/...")` resolves through the nearest manifest"; `BUILD_AND_DEPENDENCY_SYSTEM_REDESIGN.deps-in-manifest`). The only privacy rule is the member one: a field or method named `_x` is private to its module and same-directory siblings (E0405, `MEMBER_VISIBILITY.underscore-private`).
- Coherence: `plans/reference/TRAIT_COHERENCE.md` rule 2 (line 25): "There is no orphan rule beyond this: a module may implement any trait for any type as long as no other impl of that pair exists in the program." Rule 1 makes two impls of one pair E0612 wherever they are written. Impl visibility is by import closure (`YO_DESIGN.impl-visibility`).
- `plans/DECISIONS.tsv` has no row for `TRAIT_COHERENCE`; adopting a rule adds one.

## Why the premise changed

Both were decided for a tree with one package and one user, where they are harmless. They become unfixable habits once a registry exists. Two libraries that each implement a std trait for a std type make every program that imports both fail with E0612, and neither the program nor either library can repair it. "What is this package's API" is not a fact tools can read: `yo effects`, `yo doc`, RV-5's spec page, FL-3's `yo diff`, D11a's "exported" duty and SG-2's allow list all read "exported", and today that means any `export(...)` in any file. The audit's two-library conflict is argued from the rules as written; the first probe to run is two path dependencies that each implement `Display` for a std type, imported by one program (to record before this is decided).

## Options

1. **Neither.** Keep one package-less namespace; every export is API and any module may implement anything. Cost: the registry inherits both holes.
2. **Public modules only.** `[package] public = ["lib", "codec/json"]` in `yo.toml`; the entry module (`src/lib.yo`) is always public; `import("dep/x")` of an unlisted module from outside the package is an error naming the public list; inside the package and a workspace member's own tree nothing changes. A missing `public` key means "entry module only", which costs today's single user nothing because std is not a dependency package.
3. **Both rules** (the audit's shape). Option 2 plus coherence by package: a library package may write `impl(T, Tr(…))` only if it declares `T` or `Tr`; the root package (the one being built into a program) may write any impl, since nothing is downstream of it. This keeps what TRAIT_COHERENCE rule 2 wanted (derive a foreign trait for a foreign type locally, the Jai catalogue's answer to runtime reflection) and removes the case no one can fix. Cost: S to M, a manifest field, a resolver check, and one evaluator coherence check keyed on the defining package; no interaction with origins, the verifier, codegen or suspendable bodies.

## Recommendation

Option 3, decided in 0.3.x and landed before the registry opens. The first steps:

- One probe: two path dependencies that each implement `Display` for a std type, imported by one program; record what happens today (`tests/cli-cases/` golden for the result).
- A census of `vendor/` and the published packages (`markdown-yo`, `raylib-yo`, …) for deep imports and orphan impls.
- Put a line in `PACKAGE_MANAGER_DISTRIBUTION.md`: the registry does not open before both rules land.
- If adopted, `TRAIT_COHERENCE.md` rule 2 is amended and a `DECISIONS.tsv` row is added; `MEMBER_VISIBILITY.underscore-private` is unchanged (`_` stays the member rule, this is the module rule).
