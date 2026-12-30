# A mistake after a generic call in a generic definition is not reported

**Severity:** S3 — a generic function that is wrong for every type passed `yo check` as long as nobody called it.
**Found:** 2026-12-30, while the instances that a generic definition asks for were counted.
**Fixed:** 2026-12-30, with `tests/cli-cases/check-a-mistake-after-a-generic-call-in-a-generic-definition`.

```yo
{ BTreeMap } :: import("std/collections/btree-map");
late :: (fn(generic(K : Type), m : &BTreeMap(K, i32), k : &K, where(K <: Ord(K)), ensures(r >= i32(0))) -> (r : i32))({
  _found := m.get(k);
  (y : i32) = true;
  y
});
```

`yo check` said `evaluator OK`. A definition with a type mismatch that no type argument can mend is refused where it stands
(E0601). Without the line `_found := m.get(k);` this one was.

## Cause

The definition of a generic function is evaluated once with its type variables open. A call in it made an instance of the
callee at the open `K` and evaluated the callee's body. That body raised an error that only the open type causes. The
evaluation of `late` ended there, the error was kept for a real call, and the lines after it were not read.

## Fix

An instance that such an evaluation asks for at an open type is made without its body (`_waits_for_its_types`,
`src/evaluator/calls/helper.yo`). The callee has an evaluation of its own, and a real call makes an instance of its own.
In `std`, 252 places kept an error in this way, and now 174 do.
