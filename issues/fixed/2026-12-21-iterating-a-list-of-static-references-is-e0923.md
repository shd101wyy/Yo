# Iterating a list of static references is E0923 ("the result is declared over the empty origin `static`")

**Severity:** S2 — `for(&xs, …)` and `xs.iter()` over an `ArrayList(&(str, static))` were rejected, so a list of string literals could not be walked by reference.

- Found 2026-12-21 by lane `v91-strings-collect`; reproduced on develop `d24d007546` (a stage 1 of the strings integration, `is2land/stage1-24609835f6`).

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
     --> q9b.yo:6:3
note: raised here, inside the standard library
     --> std/collections/array-list.yo:1304:55
1304 |   iter : (fn(self : &Self) -> ArrayListIter(T, self))(ArrayListIter(T, self)(_list : self, _index : usize(0))),
```

## Root cause

`return_check` (`src/evaluator/utils.yo`) applies VERDICTS-74 rule 2 to a result that spells the empty origin anywhere (`type_spells_checked_static`): every parameter root is then E0923 unless the parameter's own slot spells `static`. At `T := &(str, static)` the specialized `iter` returns `ArrayListIter(&(str, static), self)`, which spells `static` in its element and `self` in its origin argument. The rule read the whole result as declared over `static` and rejected the `self` root that the result's own origin argument names.

## Fix

The static arm skips a parameter root whose name the result spells (`type_spells_origin(&fn_result_slot(ft), name)`): such a root sits in an origin the result names, which the spelled-origin check just above judges as for any other result.

Test: `tests/collections/getters-lend.test.yo`, "for(&xs, ...) and xs.iter() over ArrayList(&(str, static))" (E0923 before, passes after).
