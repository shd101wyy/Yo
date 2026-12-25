# A refinement inside another type is not equal to itself, so `ArrayList(Positive(i32))` cannot be a parameter

**Severity:** S2 — a correct program is rejected, and the message shows two identical types.

**Status:** FIXED (v0.2.95). Test: `tests/refined-types.test.yo`.

## Reproducer

```yo
{ ArrayList } :: import("std/collections/array-list");
{ Positive } :: import("std/spec/numeric");
count :: (fn(xs : ArrayList(Positive(i32))) -> usize)(xs.len());
main :: (fn() -> unit)({
  consume(count(ArrayList(Positive(i32)).new()));
});
export(main);
```

`yo check`, v0.2.93 (the predicate's number differs from run to run):

```
error[E0605]: Type mismatch for parameter "self":
- Expected: ArrayList(refine(i32, @65000000))
- Got     : ArrayList(refine(i32, @65000000))
These are two different declarations with the same name.
```

A raw pointer has it too: `id :: (fn(p : *R) -> *R)(p)` is E0604, "Function body has type `*(refine(i32, @70000000))`, but the declared result type is `*(refine(i32, @70000000))`", and `p.add(n)` on a `*R` is E0605.

## Cause

`_compat_impl` (`src/types/compatibility.yo`) compares two types by their node. The functions that call it take the outermost refinement off both sides first, so a refined parameter or result is judged as its plain type. A refinement under another type constructor reached `_compat_impl` itself, which had no arm for `RefineT`: the last arm said the two types differ.

## Fix

An arm for `RefineT`: two refinements inside another type are one type when the predicate and the refined type are the same. `ArrayList(R)` and `ArrayList(i32)` stay two types, as the C they emit is.
