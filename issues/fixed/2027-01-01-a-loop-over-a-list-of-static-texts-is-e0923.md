# A loop over `&ArrayList(&(str, static))` is E0923

**Severity:** S3 (a correct program is refused; a list of `String` is accepted)

**Status:** fixed (v0.2.100).

## Reproducer

```yo ignore
{ ArrayList } :: import("std/collections/array-list");
{ println } :: import("std/fmt");
main :: (fn() -> unit)({
  for(&ArrayList(&(str, static)).from(["ab", "cde"]), s => {
    println(s.*);
  });
});
export(main);
```

`yo check`, v0.2.96 and `try/v99-b2` (3011dd4b12):

```text
error[E0923]: Cannot return a value holding `self`: the result is declared over the empty origin `static`, which holds only values that borrow no place, and the value holds `self`.
  |
4 |   for(&ArrayList(&(str, static)).from(["ab", "cde"]), s => {
  |   ^
```

## What is known

The iterator borrows the list and its items are references to elements that are themselves `static`. The message reads the `static`
of the element as the origin of the iterator that holds `self`. Which instance of `into_iter` or `next` is judged so is not looked
at yet. `issues/fixed/2026-12-21-a-holder-spelling-static-in-a-type-argument-under-a-named-reference-is-judged-static.md` may have
the same cause.

## Fix

The refusal was the tree borrow checker's, which is deleted; the loan-facts pass accepts the program. Test: `tests/origins/accepted/a-loop-over-a-list-of-static-texts-is-e0923.yo`.
