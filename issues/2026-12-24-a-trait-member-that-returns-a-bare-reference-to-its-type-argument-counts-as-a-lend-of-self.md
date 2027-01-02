# A trait's bare `-> E` member, implemented at a reference with a named origin, counts as a lend of `self`

**Severity:** S3: a right program is refused (E0911, E0923).

**Status:** open. The tree borrow checker decides too (v0.2.100), and it refuses the program; the loan-facts pass alone accepts it. Program: `tests/origins/accepted/a-trait-members-bare-reference-result-is-its-arguments.yo`, a row of `tests/origins/BOTH-REFUSE.tsv`.

**Found:** 2026-12-24, by lane `deref-store-root`, in the probes for rule O3-tv.

## Reproducer

`issues/repros/trait-member-bare-reference-result.yo`, in short:

```yo ignore
Get :: (fn(comptime(E) : Type) -> comptime(Trait))(trait(get : (fn(self : &Self, e : E) -> E)));
impl(generic(p : Origin), H, Get(&(i32, p))(get : (fn(self : &Self, e : &(i32, p)) -> &(i32, p))(e)));
{ h := H(n : i32(2)); r = h.get(&z); };
```

`error[E0911]: Cannot store a reference to "h"`. The member writes that its result points into `p`, which is `e`'s origin. Develop refuses the direct call and the call through a bound (`via(g : &G, e : E) -> E` with `G <: Get(E)`, E0923) as well.

A member that returns `Option(E)` is right, and so is a bare `-> E` in an impl over a type parameter (`impl(generic(E : Type), W(E), Get(E)(…))`).

## Root cause

A reference result is judged by the origins its signature spells. The type that the dispatch through the trait records for the member has its origins elided, so the result reads as the union of the reference parameters. A by-value result gets its names from the call's own type (`_generic_call_result_origin_names`, `src/evaluator/utils.yo`), which returns nothing for a reference result.

## Fix direction

In `projection_call_root_args`, when the recorded result is a reference that spells no origin, read the names and the parameters' origins off the member as its impl writes it (`callee_written_type`, on the parked branch `v0292/deref-store-root`).

## What to write until then

Return `Option(E)`, or give the impl's type the parameter (`W(E)`).
