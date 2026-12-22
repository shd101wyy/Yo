# `x.clone()` with `x : E` at `E := &S` resolves to `S`'s `clone`, and the body no longer types

**Severity:** S2 — a valid program is rejected; std's generic containers of references are hit (`extend_from_slice`).

**Found:** 2026-12-22, by lane `v0292/deref-store-root`, with the v0.2.91 seed.

## Reproducer

```yo
_cl :: (fn(generic(E : Type), x : E, where(E <: Clone)) -> E)(x.clone());
S :: struct(n : i32);
derive(S, Clone);
main :: (fn() -> unit)({
  s := S(n : i32(1));
  y := _cl(&s);
  ()
});
export(main);
```

```text
error[E0601]: Cannot unify incompatible types: "S" and "&S"
  1 | _cl :: (fn(generic(E : Type), x : E, where(E <: Clone)) -> E)(x.clone());
note: in `_cl` with E = &S, instantiated here
```

`ArrayList(&ArrayList(i32)).extend_from_slice(…)` fails the same way inside `std/collections/array-list.yo`. With a
referent that has no `Clone`, `extend_from_slice` passes `yo check` (row
`tests/origins/unsound/generic-lend-list-extend-from-slice.yo` uses one).

## Root cause

By reading the two results: the specialized body looks `clone` up on `x : &S` as a method call on a reference, which
reads through to `S`'s `clone` first, while the definition's `x.clone()` is `Clone.clone` at `Self := E`. A bound's
member must be selected at the type the variable stands for. `issues/2026-12-20-box-of-a-reference-cannot-be-cloned-clone-into-at-a-reference-self-reads-its-receiver-one-layer-off.md`
is the same layer error in `CloneInto`.
