# A prelude blanket impl over every type is listed as methods of every documented type

**Severity:** S3 — tooling output only: `yo doc`, `yo context` and `yo lsp` completion show two prelude methods on every type, and `yo context` counts them as items of the user's module. No program's meaning changes. It also turned develop's battery red: `tests/internal/context-index.test.yo` pins the fixture module's item count (`alpha has 3 items, got 5`), and its self-hosted differential shard failed from bfadf49ba on.

- Filed: 2026-12-08 by lane v86-p2 (STD_RUST_ALIGNMENT P-2, the `Borrow` group), against the stage 1 of `v0286/p2-net`.
- Status: fixed 2026-12-09 (see Resolution). The P-2 Borrow PR re-recorded the affected goldens with this output: `context-describe`, `context-json`, `context-list`, the five `doc-*` cases, `lsp-completion`, `lsp-member-definition`.

## Reproducer

The `context-describe` cli-case fixture (`tests/cli-cases/context-describe/fixture/src/alpha.yo`):

```yo
//! Alpha: growable sequence helpers for the demo corpus.
/// Adds two numbers.
add :: (fn(a : i32, b : i32) -> i32)(a + b);

/// A point in the plane.
Point :: struct(x : i32, y : i32);

export(add, Point);
```

`yo context --path src alpha`, before the prelude gained `Equivalent(K)`/`Comparable(K)`:

```text
  Point  type  Point
  add    fn  fn(a : i32, b : i32) -> i32
```

After:

```text
  Point       type  Point
  add         fn  fn(a : i32, b : i32) -> i32
  compare     method  fn(self : &Self, key : &T) -> Ordering
  equivalent  method  fn(self : &Self, key : &T) -> bool
```

`yo context --path src alpha Point` adds two `#### impl(generic(T : Type), T)` sections. `yo doc` renders the same methods and impls on every type page. `yo lsp` completion after `p.` on a `Point`, after `Color.` on an enum, and after `xs.` on an `ArrayList` offers `equivalent` and `compare`.

## Root cause

The doc builder's `_extract_generic_impl_info` (`src/doc/builder.yo`) asks `get_generic_impl_doc_entries` (`src/evaluator/values/impl.yo`) for every registered generic impl that unifies with the type being documented, and lists the methods of each entry as the type's own. The prelude's identity impls, `impl(generic(T : Type), T, Equivalent(T)(...))` and `impl(generic(T : Type), T, Comparable(T)(...))`, have a bare type parameter as their receiver, so they unify with every type. `yo context` builds its item list from the same model, so it counts the methods as module items. The LSP member completion walks the same registry.

They were the first blanket impls over a bare `T` in the prelude, so no golden showed this before.

## Fix direction

Do what rustdoc does: put an impl whose receiver is a bare type parameter (a blanket impl) under its own "Blanket implementations" heading instead of the type's methods, leave it out of `yo context`'s module item list, and rank its methods after the type's own in completion (or leave them out of `Color.` variant completion). The fix should also add a cli-case or `tests/internal/doc-builder.test.yo` case that lists a blanket impl separately.

## Resolution (2026-12-09, `fix(develop)` lane v86-fixdev)

`get_generic_impl_doc_entries` (`src/evaluator/values/impl.yo`), the one enumeration behind `yo doc`'s type pages, `yo context`'s index and LSP member completion, skips an unbounded blanket impl (`_is_unbounded_blanket_impl`): one whose receiver is a bare type parameter with no bound and which states no `where`. Such an impl matches every type, so it describes its trait, not the type being documented; the trait's own entry still documents it. A blanket with a bound (`impl(generic(T : Type), where(T <: Clone), T, CloneInto(...))`) still lists its methods on the types that meet the bound.

The narrower rule was chosen over the "Blanket implementations" heading this doc proposed: the prelude's two identity impls are unbounded only because the bound they mean (`where(T <: Eq(T))`, `Ord(T)`) is never met today (`issues/fixed/2026-12-07-a-blanket-impl-whose-where-names-a-parameterized-trait-of-its-binder-is-never-met.md`), so listing `equivalent` on a type with no `==` would document a call that does not compile.

Tests: `tests/internal/context-index.test.yo` asserts `t/alpha_api` has 3 items and no `equivalent`/`compare` entry (it failed with 5 items before); the goldens #2344 re-recorded (`context-describe`, `context-json`, `context-list`, `doc-html`, `doc-json`, `doc-logo-favicon`, `doc-markdown`, `doc-name-from-manifest`, `lsp-completion`, `lsp-member-definition`) are re-recorded back without the two methods.
