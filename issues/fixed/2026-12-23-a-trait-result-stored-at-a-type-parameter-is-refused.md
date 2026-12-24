# A trait's result of a type variable, stored at a type parameter, is refused

**Severity:** S3 — a right program is E0923; reading the field instead of calling the trait's method compiles.

**Found:** 2026-12-23, by lane `deref-store-root`, in the count of right programs that the sinks of `VERDICTS-134.unnamed-held-origin` refuse. Before them the free-function form below was accepted, and the same store in a method (`self.v = s.pull()`) was already E0923.

**Status:** fixed in v0.2.94: a call's result that the definition writes with a type variable holds what the variable stands for and nothing of the call (rules O7-c point 4 and O3-tv). Both rows below are `accept`.

## Reproducer

`tests/origins/unsound/type-variable-store-of-a-trait-result.yo`, in short:

```yo ignore
Pull :: (fn(comptime(E) : Type) -> comptime(Trait))(trait(pull : (fn(self : &Self) -> E)));
take :: (fn(generic(E : Type, S : Type), a : &mut Bx(E), s : &S, where(E <: Copy, S <: Pull(E))) -> unit)({
  a.v = s.pull();
});
```

`yo check`: `error[E0923]: Cannot store "(s.pull)()" through "a": the value holds the origin of "s", and the place is declared as "E : (Copy)", a type parameter`.

The result of a free generic function is refused for the same reason (`tests/origins/unsound/type-variable-store-of-a-generic-result.yo`):

```yo ignore
_get :: (fn(generic(E : Type), b : &E, where(E <: Copy)) -> E)(b.*);
_f :: (fn(generic(E : Type), a : &mut E, b : &E, where(E <: Copy)) -> unit)({ a.* = _get(b); });
```

Write `a.* = b.*`.

## Root cause

A call whose written result is a type variable is read as a result that may lend its reference arguments, so `s.pull()` holds the place `s` refers to. `pull` writes `E`, which holds what its argument holds and lends nothing of `self`; every impl is held to that since rule O7-c (`plans/backlog/REFERENCES_AND_ORIGINS.md`), but the call does not use it yet (point 4 of the rule).

## Fix direction

O7-c point 4: through a bound, a result position typed by a type variable or an associated type holds what the variable stands for and nothing of the call. The row's header then becomes `accept`. A free generic function's result needs O3-tv's body half first (not built), because its body can still return its parameter's place there; the row `type-variable-store-of-a-generic-result.yo` waits for that.

## What to write until then

Take the holder by its own type and read the field:

```yo ignore
take :: (fn(generic(E : Type), a : &mut Bx(E), s : &Bx(E), where(E <: Copy)) -> unit)({
  a.v = s.v;
});
```
