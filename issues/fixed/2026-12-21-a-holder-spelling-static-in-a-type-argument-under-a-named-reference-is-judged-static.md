# A holder or result that spells `static` in a type argument under a named reference is judged as declared over the empty origin (E0923)

**Severity:** S2 — `for(&xs, …)` and `xs.iter()` over an `ArrayList(&(str, static))` are rejected, and so is any generic holder over a place instantiated at a static reference type (`View(&(str, static), c)(cell : &c)`), although nothing static holds a place.

- Found 2026-12-21 by lane `v91-strings-collect`; reproduced on develop `d24d007546` (a stage 1 of the strings integration, `coord-logs/v91/is2land/stage1-24609835f6`) and on the lane's `stage1-b2`.

## Reproducer

```yo
{ ArrayList } :: import("std/collections/array-list");
{ println } :: import("std/fmt");
main :: (fn() -> unit)({
  mut(xs) := ArrayList(&(str, static)).new();
  xs.push("lit");
  for(&xs, p => println(p.*));
});
export(main);
```

```
error[E0923]: Cannot return a value holding `self`: the result is declared over the empty origin `static`, which holds only values that borrow no place, and the value holds `self`.
note: raised here, inside the standard library
     --> std/collections/array-list.yo:1304:55
1304 |   iter : (fn(self : &Self) -> ArrayListIter(T, self))(ArrayListIter(T, self)(_list : self, _index : usize(0))),
```

The holder form, with a user generic type:

```yo
Cell1 :: (fn(comptime(T) : Type) -> comptime(Type))(struct(x : T));
View :: (fn(comptime(T) : Type, comptime(p) : Origin) -> comptime(Type))(struct(cell : &(Cell1(T), p)));
main :: (fn() -> unit)({
  c := Cell1(&(str, static))(x : "hi");
  v := View(&(str, static), c)(cell : &c);
  _ := v;
});
export(main);
```

```
error[E0923]: Cannot keep this value in `v`: its type is declared over the empty origin `static` (`View(&(str, static), origin(c))`), which holds only values that borrow no place, and the value holds `c`.
```

## Root cause

VERDICTS-74 rule 2 is applied to the whole holder or result whenever `type_spells_checked_static` finds the empty origin anywhere in its type (`return_check` and `_static_join_subset_check`, `src/evaluator/utils.yo`). For a nominal instance, `_checked_static_inner` (`src/types/utils.yo`) tests the TYPE ARGUMENTS before the fields. That is right for an origin argument (`H(static)`), but a type argument `T := &(str, static)` is only a static position where a field holds `T` outside a reference over another origin. `ArrayListIter(T, p)` holds `T` only under `_list : &(ArrayList(T), p)`, and `View(T, p)` holds it only under `cell : &(Cell1(T), p)`. The field walk alone would answer "not static" (its `Reference` arm: a reference over another origin borrows a place, whatever its pointee spells).

## Not the fix

Skipping, in the subset check, a root whose name the holder's type spells (tried on the lane's branch, then reverted) is unsound. `_Two(x)(s : &x, c : &x)` with `_Two(p) :: struct(s : &(i32, static), c : &(i32, p))` stores `&x` in the static field. Only the binding's join check rejects it today (`tests/origins/unsound/static-holder-named-origin-local-in-static-field.yo`, E0923), so a skipped root would let it through.

## Suggested fix

In `_checked_static_inner`'s `Struct`/`EnumT` arms, read an ORIGIN argument (an `OriginSet`) as today, but decide a TYPE argument through the fields that hold it (the instance's substituted fields). Keep the argument test only where the instance has no field to walk. The guard row above must stay E0923.

## Fix

Fixed in v0.2.100. The refusal was the tree borrow checker's, which is deleted; the loan-facts pass accepts the program, and it runs clean under the address sanitizer.

Test: `tests/origins/accepted/a-holder-spelling-static-in-a-type-argument-under-a-named-reference-is-judged-static-1.yo`, `tests/origins/accepted/a-holder-spelling-static-in-a-type-argument-under-a-named-reference-is-judged-static-2.yo` (`scripts/origins-unsound.sh`).
