# `i32.from(i16(3))` checks the argument against the FIRST impl when a builtin type has several impls of a one-argument trait

**Severity:** S2 — the spelling a Rust programmer writes for a conversion (`i32.from(x)`) is rejected with a type mismatch against an impl the call did not pick; the working spelling (`(i32 <: From(i16)).from(x)`, or `x.into(i32)`) is not the one an agent reaches for.

- Filed: 2026-12-17 by lane `v91-std-filler`, found while adding the integer `TryFrom` impls (audit gap G4, filed on `v0291/feature-audit`). Those now avoid it: `u8.try_from(n)` is a generic inherent method on the integers (`std/prelude.yo`), not a per-pair impl.
- Status: fixed 2026-12-31.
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

`Type.member` with several impls of the member is left to the call, which picks one by the argument's type. The struct and the enum arm
of `_evaluate_property_access_node` (`src/evaluator/exprs/property-access.yo`) did that. The arm for primitives took the first
entry of the registry, whatever the argument. Where the argument was a literal that fits (`bool.foo(3)`) the first impl ran without a
word: a wrong value.

## Fix

One test for the three arms, `_has_function_overloads`.

## Test

`tests/static-overloads.test.yo`.
