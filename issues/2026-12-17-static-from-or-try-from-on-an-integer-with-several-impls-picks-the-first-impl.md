# `i32.from(i16(3))` checks the argument against the FIRST impl when a builtin type has several impls of a one-argument trait

**Severity:** S2 — the spelling a Rust programmer writes for a conversion (`i32.from(x)`) is rejected with a type mismatch against an impl the call did not pick; the working spelling (`(i32 <: From(i16)).from(x)`, or `x.into(i32)`) is not the one an agent reaches for.

- Filed: 2026-12-17 by lane `v91-std-filler`, found while adding the integer `TryFrom` impls (audit gap G4, filed on `v0291/feature-audit`). Those now avoid it: `u8.try_from(n)` is a generic inherent method on the integers (`std/prelude.yo`), not a per-pair impl.
- Status: open. Reproduces on v0.2.89 (the seed) and on the tree std at `2849db18a`.
- No duplicate: `issues/2026-12-10-an-integer-into-t-is-e0610-with-the-preludes-overload-text.md` is the `.into(T)` diagnostic, a different path.

## Reproducers

`tmp/fixme.yo`, a builtin receiver with two impls of one generic trait:

```yo
Foo :: (fn(comptime(S) : Type) -> comptime(Trait))(trait(foo : (fn(value : S) -> Self)));
impl(bool, Foo(i8)(foo : (fn(value : i8) -> bool)(true)));
impl(bool, Foo(i32)(foo : (fn(value : i32) -> bool)(true)));
main :: (fn() -> unit)({
  r := bool.foo(i32(300));
});
export(main);
```

The prelude's own impls show it too, with nothing user-written (`i32` has `From(i8)` and `From(i16)`):

```yo
main :: (fn() -> unit)({
  a := i32.from(i16(3));
});
export(main);
```

`yo check tmp/fixme.yo --std-path ./std` (the first program; the second reports `Given: "i16"` at the argument):

```text
error[E0601]: Cannot unify incompatible types:
Expected: "i8"
Given: "i32"
  --> tmp/fixme.yo:8:17
  |
8 |   r := bool.foo(i32(300));
  |                 ^^^
help: run `yo explain E0601` for more information
```

The same two impls on a user struct (`W :: struct(v : u8); impl(W, TryFrom(i8)(…)); impl(W, TryFrom(i32)(…));` then `W.try_from(i32(300))`) check and run: the dispatch picks the impl by the argument's type. The witness form on the builtin works too: `(bool <: Foo(i32)).foo(i32(300))`.

## Root cause

Not traced to a line. `Type.member` over a builtin type with more than one impl of the member defers to `_select_matching_overload` (`src/evaluator/exprs/property-access.yo`, "OVERLOAD DEFER": `registry_methods.len() > 1` returns `false` so function.yo disambiguates by argument), which works for a struct; for a builtin receiver the call is unified against the first registered impl's parameter. The `.into(T)` form is unaffected because it dispatches on the type argument.

## Fix shape

Make the multi-impl static call on a builtin receiver select by argument type as it does for a struct.

## Test

Lands with the fix, in `tests/prelude.test.yo`: `i32.from(i16(3))` is `i32(3)` and `i32.from(i8(3))` is `i32(3)` (two `From` impls on `i32`), and a user trait with two impls on `bool` called as `bool.foo(i32(300))`.
