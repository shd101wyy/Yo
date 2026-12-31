# A trait method returning `Option(Self.Item)` under a where clause emits an undeclared call

**Severity:** S2: a valid program that `check` accepts fails in the C compiler.

**Status: FIXED** in v0.2.99 (2026-12-31). Found 2026-10-03 while documenting trait where-clause projection (agent-knowledge consolidation K1). **Measured on:** yo 0.2.49, `--std-path ./std`.

## Symptom

```rust
{ println } :: import("std/fmt");
Source :: trait(Item : Type, first : (fn(self : Self) -> Self.Item));
Peek :: trait(peek : (fn(self : Self) -> Option(Self.Item)), where(Self <: Source));
Box1 :: struct(n : i32);
impl(Box1, Source(Item : i32, first : (self -> self.n)));
impl(Box1, Peek(peek : (self -> .Some(self.n))));
main :: (fn() -> unit)({
  p := Box1(n : i32(7)).peek();
  println(p.unwrap_or(i32(0)));
});
export(main);
```

- `yo check`: evaluator OK.
- `yo compile`: `error: call to undeclared function 'fn_yo_id_…'`, then an `int`-to-struct initialization error at the same site.

Returning a bare `Self.Item` from `peek` instead of `Option(Self.Item)` compiles and runs.

## Expected

The program prints `7`.

## Root cause

An impl's member is given the type that the trait declares, with `Self` and the trait's own associated types replaced. `Item` is not the trait's own here: `where(Self <: Source)` brings it. Nothing replaced it, so the member had the result `Option(Item)` with an open `Item`, no call resolved it, and the function was never emitted. A bare `Self.Item` as the whole result worked because the body's type stood in for it.

## Fix (v0.2.99)

`_with_associated_types` (`src/evaluator/values/impl.yo`) replaces the trait's own associated types and those of every trait that the trait's `where(Self <: …)` names with what the receiver's impl of that trait gives, wherever the signature holds them. It runs for a concrete impl, a generic impl and a default body. The last two did not get as far as C: a generic impl was E0610 on `Option(Item)`, and a default body was "Failed to infer enum variant type".

**Test.** `tests/impl-associated-type-bound.test.yo`, "an associated type of the trait that a trait builds on".
