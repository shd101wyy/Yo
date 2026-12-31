# A tuple implements no `Eq`, `Ord`, `Hash`, `Default` or `Debug`

**Severity:** S2 — a tuple cannot be a `HashMap` key or a `HashSet` element, cannot be compared, and cannot sit in a struct that derives `Eq`, `Ord`, `Hash` or `Debug`; every one of these is a valid program in Rust.

- Filed: 2026-12-16 from the language-feature gap audit (G2, N5).
- Status: fixed 2026-12-17 for arities 2 to 4 (`v0291/std-filler`, v0.2.91); arity 5 and up is filed separately (see Fix).
- No duplicate: a grep of `issues/` for tuple together with `Eq`, `Hash` or `Debug` finds only unrelated docs.
- Why a separate doc: the container half of the audit's table is std impls, one PR per module (`issues/fixed/2026-12-16-std-containers-and-bool-lack-eq-ord-hash-and-default-impls.md`). A tuple has no arity-generic impl form: with no macros and no variadic generics, the fix is a compiler builtin like `derive`, so the fix, the owner and the release differ. `REMOVE_MACROS.D7` closes the derivable list at seven traits; this adds impls of those seven for a builtin type, not an eighth derivable trait.

## Reproducer

`tmp/fixme.yo`:

```yo
{ assert } :: import("std/assert");
{ HashSet } :: import("std/collections/hash-set");
main :: (fn() -> unit)({
  mut(s) := HashSet(Tuple(i32, i32)).new();
  s.insert((i32(1), i32(2)));
  assert(s.len() == usize(1), "tuple element");
});
export(main);
```

`yo check tmp/fixme.yo --std-path ./std`, tree binary `yo 0.2.89` (`75fb98bd8`) over the std of `92858b5c8`, 2026-12-16 (the first lines):

```text
error[E0602]: Type Tuple(0 : i32, 1 : i32) does not implement required trait (== : fn(lhs : &Self, rhs : &Tuple(0 : i32, 1 : i32)) -> bool, != : fn(lhs : &Self, rhs : &Tuple(0 : i32, 1 : i32)) -> bool).
   --> tmp/fixme.yo:4:13
   |
 4 |   mut(s) := HashSet(Tuple(i32, i32)).new();
   |             ^^^^^^^

note: raised here, inside the standard library
   --> std/collections/hash-set.yo:60:13
```

The comparison forms (`a == b`, `a < b` over two `(i32, i32)` values) are E0601 with a misleading message, filed as `issues/fixed/2026-12-16-a-tuple-comparison-without-an-eq-impl-is-e0601-expected-bool-given-unit.md`. `` `${t:?}` `` over a tuple is E0610 `No method "debug_fmt" on Tuple(0 : i32, 1 : i32)`.

## Table (audit probes `a1`, `a3`, `a7`, `a8`, `b4`; the `Tuple(i32, i32)` row of `Type.impls`)

| Trait | `Tuple(i32, i32)` |
| --- | --- |
| `Eq` | no |
| `Ord` | no |
| `Hash` | no |
| `Default` | no |
| `Debug` | no |
| `Clone` | yes |
| `Display` | no (by design: a tuple has no canonical text) |

## Root cause

To confirm. A tuple's type is `Tuple(0 : T0, 1 : T1, …)`, one type per arity, and an `impl(generic(…), Tuple(…), …)` header cannot be written over an arbitrary arity. `Clone` is the one trait the table shows for a tuple (how it is provided is not traced here). The expected fix: a builtin that supplies the five impls for every arity from the field walker `derive` already uses (RM-2, RF-1), each impl requiring the trait of every element.

## Test

Lands with the fix: a row per trait in `tests/tuple-trait-impls.test.yo` (a new file, named by the fix): equality and ordering over pairs and triples (the lexicographic rule), a `HashMap` keyed by a pair, `derive(T, Eq, Ord, Hash, Debug)` over a struct with a tuple field, and `Default`. A negative row: a tuple with an element that lacks the trait reports E0602 naming the element.

## Fix

Fixed 2026-12-17 by `v0291/std-filler` (v0.2.91) for tuples of 2, 3 and 4 elements: `Eq`, `Ord` (lexicographic),
`Hash`, `Default` and `Debug` impls written per arity in `std/prelude.yo` and `std/fmt/display.yo`, as the prelude's
tuple `Clone` already was. A pair is a `HashMap` key and a `HashSet` element, and sits in a struct that derives the
five traits.

Tests: `tests/tuple-trait-impls.test.yo` (pairs, triples and quadruples: equality, lexicographic order, sorting, a
`HashSet` element, a `HashMap` key, `Default`, and `derive` over a struct with a tuple field).

A tuple of 5 or more elements still implements none of the five: an impl header cannot be written over an arbitrary
arity. That remainder is filed as
`issues/2026-12-17-a-tuple-of-five-or-more-elements-implements-no-eq-ord-hash-default-or-debug.md`.
