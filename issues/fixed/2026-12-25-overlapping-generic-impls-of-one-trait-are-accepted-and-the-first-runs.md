# Two generic impls of one trait that cover one type are accepted, and the first one written runs

**Severity:** S1: another impl's member runs, with no diagnostic; which one depends on the order of the two impls.

Found 2026-12-25 by lane impl-resolution. Measured with the released v0.2.93.

## Reproducers

`Un` is a trait and `_G` a type constructor in all of them:

```yo
Un :: trait(un : (fn(self : &Self) -> i32));
_G :: (fn(comptime(T) : Type) -> comptime(Type))(struct(a : T));
_H :: (fn(comptime(T) : Type, comptime(U) : Type) -> comptime(Type))(struct(a : T, b : U));
```

| First impl | Second impl | Receiver | Runs |
| --- | --- | --- | --- |
| `impl(generic(T : Type), _H(T, i32), Un(…))` | `impl(generic(T : Type), _H(i32, T), Un(…))` | `_H(i32, i32)` | the first |
| `impl(generic(T : Type), _G(T), Un(…))` | `impl(generic(T : Type), _G(Option(T)), Un(…))` | `_G(Option(i32))` | the first |
| `impl(generic(T : Type), where(T <: Clone), T, Un(…))` | `impl(generic(T : Type), _G(T), Un(…))` | `_G(i32)`, with `derive(generic(T : Type), where(T <: Clone), _G(T), Clone)` | the first |
| `impl(generic(T : Type), _G(T), Iterator(Item : T, …))` | `impl(generic(T : Type), _G(Option(T)), Iterator(Item : u8, …))` | `_G(Option(i32))` | the first, `next` and `Item` |

Expected: E0612 at the second impl, as for a blanket impl beside a concrete one
(`plans/reference/TRAIT_COHERENCE.md`, rules 1 and 3). `yo check` accepts each of them. The first row is
`issues/repros/2026-12-25-overlapping-generic-impls-of-one-trait-are-accepted-and-the-first-runs.yo`; it prints 1.

The order matters to more than the winner. With

```yo ignore
impl(generic(T : Type), where(T <: M1), T, Un(…));
impl(generic(T : Type), _G(T), Un(…));
impl(generic(T : Type), _G(T), M1(…));
```

the first two overlap only through the third, which no check of the first two can see when it stands below them.

## Root cause

`_check_generic_impl_coherence` (`src/evaluator/values/impl.yo`) compares a generic impl with the registered generic
ones by one text (`_generic_impl_trait_site_shape`): the receiver and the trait with the binders renamed by position.
Only two impls with an identical header have one text. Whether two different headers name one type is asked nowhere, and
a lookup takes the first entry that matches.

The same text is too coarse in the other direction:
[a trait argument no member mentions](2026-12-25-two-generic-impls-of-a-trait-are-duplicates-when-no-member-mentions-the-argument.md),
and [a value argument of the receiver](2026-12-25-generic-impls-for-two-values-of-a-type-constructors-argument-are-refused.md).

## Fix

Fixed 2026-12-25 (v0.2.95): each second impl is E0612, in either order
([`plans/reference/TRAIT_COHERENCE.md`](../../plans/reference/TRAIT_COHERENCE.md), "Overlap"). Where a bound alone keeps two
impls apart, the claim it rests on is recorded, and the impl that makes it true is the error. Tests:
`tests/impl-overlap.test.yo` and the `check-coherence-two-modules-overlap-*` and `check-coherence-a-bound-met-*` cases in
`tests/cli-cases/`.
