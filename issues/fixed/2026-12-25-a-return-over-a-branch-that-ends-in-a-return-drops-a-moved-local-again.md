# A `return` over a branch that ends in a `return` drops a local again that the branch moved

**Severity:** S1 (a double free in safe code)
**Status:** fixed on `v0294/nested-return-leak`
**Found:** 2026-12-25, beside `2026-12-25-a-return-beside-a-move-in-a-nested-branch-leaks-the-local.md`

## Reproducer

```yo
{ String } :: import("std/string");
{ println } :: import("std/fmt");
take :: (fn(s : String) -> usize)(s.len());
f :: (fn(k : i32) -> usize)({
  e := `a long enough text to be on the heap ${k}`;
  if(k > i32(0), {
    return(cond((k == i32(1)) => take(e), true => return(usize(3))));
  });
  e.len()
});
main :: (fn() -> unit)({
  println(f(i32(1)));
});
export(main);
```

`yo compile --optimize 0 --sanitize address` with v0.2.93, then the program:

```
ERROR: AddressSanitizer: attempting double-free
```

It needs all of these: a `return` whose operand is a `cond`, `match` or `if`; an arm of it that moves the local; a last arm that ends in another `return`; and a branch around the outer `return`. No code in `src/`, `std/` or `tests/` had the shape.

On v0.2.93, bind the result first:

```yo ignore
r := cond((k == i32(1)) => take(e), true => return(usize(3)));
return(r);
```

## Root cause

The move is kept for the outer `return` as "in effect after the inner branch's last token" (`UndoneMove.after`). The inner `return`, the branch and the outer `return` all end at that token (`3` above), so the outer `return` did not count as after the branch, and the local's drop was attached to it.

## Fix

The one of the leak beside it: an exit and a branch are ordered by both ends (`ends_after`, `src/env.yo`).

Test: `tests/nested-branch-exit-drops.test.yo`, the rows whose operand is a branch that ends in a `return`.
