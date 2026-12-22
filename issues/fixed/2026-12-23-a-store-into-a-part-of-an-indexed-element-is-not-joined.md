# A store into a part of an indexed element is not joined

**Severity:** S1: `yo check` accepts a store of a reference in a field of a list element when the list outlives what the reference points into. The list's next read is a stack-use-after-scope in safe code.

**Found:** 2026-12-23, by lane `array-origins`, when the probe of a list of arrays was checked in a process of its own. A batch check had shown a different error there (`issues/check-of-the-tests-directory-leaks-state-between-files.md`). v0.2.91 accepts it.

## Reproducer

`tests/origins/unsound/list-element-field-store.yo`, in short:

```yo ignore
mut(h) := ArrayList(G(&T)).new();
h.push(G(&T)(v : &base));
{
  xs := T(n : i32(7), m : i32(0));
  r := &xs;
  h(usize(0)).v = r;
};
q := h(usize(0)).v;
```

`yo check` exits 0. Compiled with `--sanitize address` and run: `AddressSanitizer: stack-use-after-scope`. `h(usize(0)) = r` over a list of references is E0911.

## Root cause

A store in a place joins the value's origin into the binding the place is rooted at. `_place_root_variable` (`src/evaluator/exprs/assignment.yo`) walks fields and array elements and stops at a type that dispatches `Index`. `_index_place_root` then looked for an `Index` step at the outermost position only. A store with an `Index` step further in (`h(i).v`, `h(i)(j)`, `h.v(i).v`) had no root, so nothing was joined and no declared origin was compared.

## Fix

`_index_place_root` walks the whole place: a field, a tuple slot, an array element or an `Index` element at every step.

## Tests

`tests/origins/unsound/list-element-field-store.yo`, `-field-store-in-a-struct`, `-field-store-parameter` and `list-element-element-store.yo`, each with a `-pos` control.
