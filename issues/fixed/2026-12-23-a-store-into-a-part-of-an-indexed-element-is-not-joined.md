# A store into a part of an indexed element is not joined

**Severity:** S1 — `yo check` accepts a store of a reference in a field of a list element when the list outlives what the reference points into, and the list's next read is a stack-use-after-scope in safe code.

**Status:** Fixed in v0.2.96: the loan-facts pass decides (`plans/backlog/LOAN_FACTS_PASS.md` §8.5, item 2) and refuses it. Tests: `tests/origins/facts/review/element-part-store.yo` (E0911), `tests/origins/facts/review/element-part-store-in-a-struct.yo` (E0911).

**Found:** 2026-12-23, by lane `array-origins`, when the probe of a list of arrays was checked in a process of its own. A batch check had shown a different error there (`issues/check-of-the-tests-directory-leaks-state-between-files.md`).

## Reproducer

`issues/repros/2026-12-23-a-store-into-a-part-of-an-indexed-element-is-not-joined.yo` and `…-in-a-struct.yo` (the list is a field of a struct). In short:

```yo ignore
mut(h) := ArrayList(G(&T)).new();
h.push(G(&T)(v : rb));
{
  xs := T(n : i32(7), m : i32(0));
  r := &xs;
  h(usize(0)).v = r;
};
q := h(usize(0)).v;
```

`yo check` exits 0 for both. Compiled with `--sanitize address --optimize 0 --cc clang` and run:

```text
ERROR: AddressSanitizer: stack-use-after-scope on address 0x7bffb36ff0c0 at pc 0x5555556774a5 bp 0x7bfff3ffec70 sp 0x7bfff3ffe430
READ of size 8 at 0x7bffb36ff0c0 thread T1
```

The parameter form is accepted as well, where E0923 is due:

```yo ignore
_put :: (fn(generic(p : Origin, q : Origin), a : &mut ArrayList(G(&(T, p))), v : &(T, q)) -> unit)({
  a.*(usize(0)).v = v;
});
```

## Root cause

A store in a place joins the value's origin into the binding the place is rooted at. `_place_root_variable` (`src/evaluator/exprs/assignment.yo`) walks fields and array elements and stops at a type that dispatches `Index`. `_index_place_root` then looks for an `Index` step at the outermost position only. A store with an `Index` step further in (`h(i).v`, `h(i)(j)`, `h.v(i).v`) has no root, so nothing is joined and no declared origin is compared.

## Fix

`_index_place_root` walks the whole place: a field, a tuple slot, an array element or an `Index` element at every step. A fix of this shape was written on `v0293/array-origins-wall`, which never merged. Tests: the reproducers as rows of `tests/origins/unsound/` (E0911, E0923 for the parameter form), each with an accepted twin.
