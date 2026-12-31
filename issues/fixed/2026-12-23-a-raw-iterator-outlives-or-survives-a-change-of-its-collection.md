# A raw iterator outlives its collection, or survives a rehash of it

**Severity:** S1: code without `unsafe(...)` checks clean and reads freed memory.

- **Status:** fixed in the PR that lands VERDICTS-112 Generation A (v0.2.93). No release has it: until then a file needed `pragma(Pragma.AllowUnsafe)` to hold the iterator's `Option(*(T))`.
- **Found:** 2026-12-23, by the design review of the raw-pointer flow rule (VERDICTS-133, fact 7).

## Reproducer

```yo
{ HashMap } :: import("std/collections/hash-map");
{ println } :: import("std/fmt");
main :: (fn() -> unit)({
  mut(m) := HashMap(i32, i32).new();
  _ := m.insert(i32(1), i32(2));
  mut(it) := m.iter_raw();
  drop(m);
  n := match(it.next(), .Some(_) => i32(1), .None => i32(0));
  println(&n);
});
export(main);
```

`yo check` accepted it. AddressSanitizer: heap-use-after-free in `HashMapRawIter.next`, which reads the control bytes. An `insert` loop in place of the `drop` rehashes the table under the iterator, with the same result.

## Root cause

The seven raw iterators (`ArrayList`, `Deque`, `HashMap`, `HashSet`, `OrderedMap`, `BTreeMap`, `PriorityQueue`) copied the buffer pointer and the length, so they carried no origin and nothing kept the collection still. That was the contract of `pragma(Pragma.AllowUnsafe)` code (decision 39). VERDICTS-112 lets any file hold a pointer, and `it.next()` is a safe call, so the contract had no `unsafe(...)` to stand on.

## Fix

Each iterator holds a reference to its collection, `ArrayListRawIter(T, p)` a `&(ArrayList(T), p)`, and reads the buffer through it. A write, move or drop of the collection while the iterator lives is E0911. A yielded `*(T)` still carries no borrow: reading it is `unsafe(...)`.

Pinned by `tests/origins/unsound/raw-iterator-outlives-its-map.yo`, `raw-iterator-insert-during-the-walk.yo`, `raw-iterator-list-outlives-its-list.yo`, and the control `raw-iterator-insert-after-the-walk-pos.yo`.
