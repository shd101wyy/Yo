# A prelude blanket impl over every type is listed as methods of every documented type

**Severity:** S3 — tooling output only: `yo doc`, `yo context` and `yo lsp` completion show two prelude methods on every type, and `yo context` counts them as items of the user's module. No program's meaning changes.

- Filed: 2026-12-08 by lane v86-p2 (STD_RUST_ALIGNMENT P-2, the `Borrow` group), against the stage 1 of `v0286/p2-net`.
- Status: open. The P-2 Borrow PR re-records the affected goldens with this output: `context-describe`, `context-json`, `context-list`, the five `doc-*` cases, `lsp-completion`, `lsp-member-definition`.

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
