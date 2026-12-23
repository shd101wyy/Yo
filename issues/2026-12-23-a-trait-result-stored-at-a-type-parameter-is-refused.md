# A trait's result of a type variable, stored at a type parameter, is refused

**Severity:** S3 — a right program is E0923; reading the field instead of calling the trait's method compiles.

**Found:** 2026-12-23, by lane `deref-store-root`, in the count of right programs that the sinks of `VERDICTS-134.unnamed-held-origin` refuse. Before them the free-function form below was accepted, and the same store in a method (`self.v = s.pull()`) was already E0923.

## Reproducer

`tests/origins/unsound/type-variable-store-of-a-trait-result.yo`, in short:

```yo ignore
Pull :: (fn(comptime(E) : Type) -> comptime(Trait))(trait(pull : (fn(self : &Self) -> E)));
take :: (fn(generic(E : Type, S : Type), a : &mut Bx(E), s : &S, where(E <: Copy, S <: Pull(E))) -> unit)({
  a.v = s.pull();
});
```

`yo check`: `error[E0923]: Cannot store "(s.pull)()" through "a": the value holds the origin of "s", and the place is declared as "E : (Copy)", a type parameter`.

## Root cause

A call whose written result is a type variable is read as a result that may lend its reference arguments, so `s.pull()` holds the origin of `s`. The definition of `pull` writes `E`, which holds what its argument holds and lends nothing of `self`. A generic body can break that today (rule O3-tv, VERDICTS-135 §5, not built), which is why the call is read this way.

## Fix direction

After O3-tv holds for every body, a call reads a result written as a type variable as what the variable's argument holds, with no lend of an operand. The row's header then becomes `accept`.

## What to write until then

Take the holder by its own type and read the field:

```yo ignore
take :: (fn(generic(E : Type), a : &mut Bx(E), s : &Bx(E), where(E <: Copy)) -> unit)({
  a.v = s.v;
});
```
