# `HashSet`'s set operations reject a move-only element type

**Severity:** S3. The program is rejected with a clear error; no wrong code. A `HashSet(String)` cannot take a
`union`, `intersection`, `difference` or `symmetric_difference`.

Found 2026-12-18 by the v0.2.91 lane `btreeset`, while giving `BTreeSet` the same operations. It reproduces on a
stage 1 built from develop `bee4c4dcb`.

## Reproducer

`issues/repros/2026-12-18-hashset-set-operations-reject-a-move-only-element-type.yo`:

```yo
{ println } :: import("std/fmt");
{ HashSet } :: import("std/collections/hash-set");
{ String } :: import("std/string");
main :: (fn() -> unit)({
  mut(a) := HashSet(String).new();
  a.insert(`apple`);
  mut(b) := HashSet(String).new();
  b.insert(`pear`);
  {
    u := a.union(&b);
    println(`${u.len()}`);
  };
  println(`${a.contains("apple")} ${b.contains("pear")}`);
});
export(main);
```

```text
error[E0901]: use of moved value: cannot copy `p.*`, whose type `String` is move-only, and it cannot be moved either: it is the value a pointer or reference points to, and that storage still owns it (a dereference copies, it never moves).
    --> issues/repros/2026-12-18-hashset-set-operations-reject-a-move-only-element-type.yo:10:11
    |
 10 |     u := a.union(&b);
    |           ^
note: raised here, inside the standard library
    --> std/collections/hash-set.yo:249:23
    |
249 |           out.insert(p.*);
```

## Root cause

`union`, `intersection`, `difference` and `symmetric_difference` (`std/collections/hash-set.yo`) build an owned
set by inserting `p.*`, where `p` is the `*T` that `iter_raw()` yields. That is a copy, so it type-checks only for a
`Copy` element type; nothing in the signatures says so. `BTreeSet`'s operations
(`std/collections/btree-set.yo`) take `where(T <: Clone)` and insert `….clone()`.

## Fix

The four methods take `where(T <: Clone)` and insert `p.*.clone()` (`std/collections/hash-set.yo`), as `BTreeSet`'s
do.

## Test

`tests/collections/hash-set.test.yo`, "HashSet(String) set operations clone the elements they copy": each operation
over two `HashSet(String)`s, and both operands kept. It was E0901 before the fix.
