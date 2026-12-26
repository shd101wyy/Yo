# Two generic impls of `From` over different binders of one type constructor are accepted, and the second is never found

**Severity:** S3 — a wrong diagnostic, no wrong code: both `impl` statements are accepted, and every use of the second reports E0601 against the first impl's binder, at the use and inside the prelude. The two impls overlap when the binders are the same type, so the defect is that neither rule fires: no E0612 at the second `impl`, and no resolution by the trait's argument at the use.

**Found:** 2026-12-18, probing [`plans/backlog/COMPOSABLE_EFFECTS.md`](../../plans/backlog/COMPOSABLE_EFFECTS.md) §3.2 (can a union type be a library) with the released v0.2.90 and v0.2.89. Not re-run on develop.

## Reproducer

`tmp/fixme.yo`:

```yo
A :: enum(A1);
B :: enum(B1);
Either :: (fn(comptime(X) : Type, comptime(Y) : Type) -> comptime(Type))(
  enum(L(x : X), R(y : Y))
);
impl(generic(X : Type, Y : Type), Either(X, Y), From(X)(from : (e -> .L(e))));
impl(generic(X : Type, Y : Type), Either(X, Y), From(Y)(from : (e -> .R(e))));
left :: (fn(a : A) -> Either(A, B))((Either(A, B) <: From(A)).from(a));
right :: (fn(b : B) -> Either(A, B))((Either(A, B) <: From(B)).from(b));
main :: (fn() -> unit)({});
export(main);
```

`yo check tmp/fixme.yo`:

```text
error[E0601]: Cannot unify incompatible types:
Expected: "A"
Given: "B"
  --> tmp/fixme.yo:9:69
  |
9 | right :: (fn(b : B) -> Either(A, B))((Either(A, B) <: From(B)).from(b));
  |                                                                     ^
```

`left` is accepted. Through `try` the same error is reported at the `try` and at `__yo_try_from` in the prelude.

## Root cause

Not traced to a line. The witness `(Either(A, B) <: From(B))` names the trait argument, and the generic-impl matcher answers with the first registered impl whose receiver pattern matches `Either(A, B)`, which is the `From(X)` one with `X := A`. [`plans/reference/TRAIT_COHERENCE.md`](../../plans/reference/TRAIT_COHERENCE.md) keys duplicates on the trait's instantiation id, and `From(X)` and `From(Y)` are different ids until they are instantiated, so rule 1 does not see the pair either.

## Fix direction

One of two, and the first is the one coherence asks for: two generic impls of one trait constructor on one receiver pattern, whose trait arguments unify under some instantiation, are E0612 at the second `impl` (Rust rejects the same pair as conflicting). Otherwise the matcher must select by the trait's argument. A test: the reproducer reports E0612 naming both sites.

## Fix

Fixed 2026-12-25 (v0.2.95): the second impl is E0612, naming the first
([`plans/reference/TRAIT_COHERENCE.md`](../../plans/reference/TRAIT_COHERENCE.md), "Overlap"). `From(X)` and `From(Y)` are
one trait for `Either(A, A)`. Test: `tests/impl-overlap.test.yo`.
