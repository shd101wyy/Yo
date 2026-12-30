# A mistake after a generic call in a generic definition is not reported

**Severity:** S3 — a generic function that is wrong for every type passes `yo check` as long as nobody calls it.
**Found:** 2026-12-30, while the instances that a generic definition asks for were counted.

```yo
{ BTreeMap } :: import("std/collections/btree-map");
late :: (fn(generic(K : Type), m : &BTreeMap(K, i32), k : &K, where(K <: Ord(K)), ensures(r >= i32(0))) -> (r : i32))({
  _found := m.get(k);
  (y : i32) = true;
  y
});
```

`yo check` says `evaluator OK`. A definition with a type mismatch that no type argument can mend is refused where it stands
(E0601). Without the line `_found := m.get(k);` this one is.

## Cause

The definition of a generic function is evaluated once with its type variables open. A call in it makes an instance of the
callee at the open `K` and evaluates the callee's body. That body raises an error that only the open type causes. The
evaluation of `late` ends there, the error is kept for a real call, and the lines after it are not read. In `std`, 252 places
keep an error in this way.

## A fix that was tried

An instance that such an evaluation asks for at an open type was made without its body. The line was reported, and in `std` 174
places kept an error. But right programs did not compile any more
(`plans/backlog/INSTANCES_BY_SUBSTITUTION.md` §6, step 2), so it did not land.
