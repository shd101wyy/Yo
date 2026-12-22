# The origins of an array's element type are named nowhere

**Severity:** S1 — `yo check` accepts a store of a reference of origin `q`, read out of an `Array(&(T, q), n)` parameter, into storage declared over `p`. The stored reference outlives what it points into: a stack-use-after-scope in safe code.

**Found:** 2026-12-22, by lane `deref-store-root`, while probing the shapes a parameter's reference can be read out of. H2's stage 1 and that lane's stage 1 both accept it.

## Reproducer

`tests/origins/unsound/array-element-stored.yo`, in short:

```yo ignore
_put :: (fn(generic(p : Origin, q : Origin), a : &mut&(T, p), xs : &Array(&(T, q), usize(1))) -> unit)({
  a.* = xs(usize(0));
});
_mk :: (fn(generic(E : Type), e : E) -> Array(E, usize(1)))(Array(E, usize(1))(e));
```

`main` calls it with an `o` that outlives a block and an array holding a reference to a list of that block, then reads `o`. `yo check` exits 0. Compiled with `--sanitize address` and run: `AddressSanitizer: stack-use-after-scope`. The generic `_mk` builds the array, because the direct constructor over a reference type does not compile (`issues/2026-11-12-an-array-constructor-over-a-reference-element-type-emits-invalid-c.md`).

The same function over `xs : &ArrayList(&(T, q))` is E0923, as it should be (`tests/origins/unsound/param-origin-element-read.yo`). A by-value `xs : Array(&(i32, q), usize(2))` is accepted as well.

## Root cause

The walks that name a type's origins go into references, a nominal's type arguments and tuples, and have no arm for `Array(element, …)` or for a slice: `origin_param_names_of`, `_pos_origin_names_into`, `_rigidify_elided_origins` and `_type_has_elided_origin` in `src/evaluator/utils.yo`, `_spelled_origins_into` and `_type_spells_origin_at` in `src/types/definitions.yo`. (`type_carries_origin` has both arms.) The parameter `xs` names no origin, so the element read holds nothing.

The six named above were not all of them. 28 of the compiler's recursive walks over a type name, compare or rebuild its origins or look for a cell in it. 25 of those had no arm for an array or a slice, and the two that look for a cell had none for a slice (`issues/fixed/2026-12-22-a-cell-in-an-element-of-a-list-or-a-slice-is-not-seen-as-one.md`).

## Fix

A type's origin parts are listed in one place, `origin_parts` in `src/types/definitions.yo`: a nominal's type arguments, a tuple's fields, an array's or a slice's element, a refinement's inner type. `with_origin_parts` rebuilds a type from them and `origin_parts_pair` walks two types side by side (an array lent as a slice pairs with it). 23 of the walks take their parts from that list in one `_ =>` arm in place of an arm per constructor, so a new constructor is added once. A walk that goes field by field (`_pos_origin_names_into`, whose element step is written `<0>`) or that treats a constructor in its own way keeps its own arms.

Rows: `tests/origins/unsound/array-*.yo` and `slice-*.yo`, each with its accepted control `-pos.yo`.
