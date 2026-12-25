# Two generic impls of one trait are refused as duplicates when no member mentions the trait's argument

**Severity:** S3 — a valid program is refused with E0612; its concrete form is accepted.

Reproducer: `issues/repros/two-generic-impls-over-an-argument-no-member-mentions.yo`.

```yo
Un :: (fn(comptime(A) : Type) -> comptime(Trait))(trait(un : (fn(self : &Self) -> i32)));
_G :: (fn(comptime(T) : Type) -> comptime(Type))(struct(a : T));
impl(generic(T : Type), _G(T), Un(bool)(un : (fn(self : &Self) -> i32)(i32(1))));
impl(generic(T : Type), _G(T), Un(i32)(un : (fn(self : &Self) -> i32)(i32(2))));
```

```
error[E0612]: Trait "(un : fn(self : &Self) -> i32)" is already implemented for type "_G(T)" (first impl: ph.yo:4:1). A type implements a trait at most once.
```

With `_G(u8)` for the receiver of both impls, the program compiles and
`(_G(u8) <: Un(bool)).un` and `(_G(u8) <: Un(i32)).un` are 1 and 2. A trait
over a value (`Tag(usize(3))` and `Tag(usize(4))`) is refused the same way.

## Root cause

`_generic_impl_trait_site_shape` (`src/evaluator/values/impl.yo`) names the
trait by `_decl_identity_key_of` of its type, which is built from its members,
and by its constructor. `Un(bool)` and `Un(i32)` have the same members and the
same constructor. When a member mentions the argument, the members differ and
the two impls are accepted.

## Fix direction

The shape has to hold the trait's arguments: `lookup_trait_type_args`, each
under the same canonical substitution as the receiver, and
`lookup_trait_value_args`.

## Fix

Fixed 2026-12-25 (v0.2.95): two impls are compared by unifying their headers, which hold the trait's type and value
arguments ([`plans/reference/TRAIT_COHERENCE.md`](../../plans/reference/TRAIT_COHERENCE.md), "Overlap"). Test:
`tests/impl-overlap.test.yo`.
