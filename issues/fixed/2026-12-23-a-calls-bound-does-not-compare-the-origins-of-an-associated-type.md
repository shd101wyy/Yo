# A call's bound does not compare the origins of an associated type (use after free in safe code)

**Severity:** S1 — a safe program is accepted by `yo check` and reads freed memory: `where(C <: Iterator(Item := &(i32, static)))` accepts an iterator over a local, and a bound over an origin that a parameter names too lets the callee store the item there.

- Filed: 2026-12-23, found while fixing `issues/fixed/2026-12-22-an-impls-associated-type-is-not-checked-against-the-traits-bound-on-it.md`. Present on develop `c585f0c474`.

## Reproducers

Rows of `tests/origins/unsound/`, each accepted by `yo check` before the fix:

| Row | Bound | What the callee does |
| --- | --- | --- |
| `o7c-call-bound-item-static.yo` | `Iterator(Item := &(i32, static))` | returns the item as `static` |
| `o7c-call-bound-item-stored.yo` | `Iterator(Item := &(i32, p))`, with `s : &mut S(p)` | stores the item in `s` |
| `o7c-call-bound-item-returned.yo` | `Iterator(Item := &(i32, q))`, with `d : &(i32, q)` | returns the item as `&(i32, q)` |

The first two were compiled with `--sanitize address`: `heap-use-after-free` on the read after the block that owns the place.

## Root cause

`_check_associated_type_constraints` (`src/evaluator/trait-checking.yo`) compares the impl's associated type with the bound's by `are_types_compatible`, which ignores origins. The bound's origin was solved from the other arguments alone, so nothing related the item to it.

## Fix

Two checks, one comparison (`associated_type_origin_excess`, `src/evaluator/values/impl.yo`), which the impl-side check uses too:

- A bound that spells `static` is not met by an associated type over another origin, wherever a bound is proved (`static_item_excess`).
- At a call (`_check_bound_item_origins`, `src/evaluator/calls/helper.yo`), an origin of the bound that a parameter spells too is read as the argument's, and the associated type must fit it (E0923). An origin that only the bound names is still the item's own.

An argument whose type shows no origin there (`&d` at `d : &(i32, q)`) counts as unknown, and only an item that borrows no place is accepted beside it.

## Test

The rows above, and their accept controls `o7c-call-bound-item-*-pos.yo`.
