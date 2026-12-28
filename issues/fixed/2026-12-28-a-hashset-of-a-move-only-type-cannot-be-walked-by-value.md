# `for(set, …)` over a `HashSet` of a move-only type is E0901, raised inside std

**Severity:** S2 — a valid by-value walk of a `HashSet(String)` is rejected.

**Found:** 2026-12-28, while fixing `issues/fixed/2026-11-29-a-deque-of-a-move-only-type-cannot-be-walked-by-value.md`.

## Reproducer

```yo
{ String } :: import("std/string");
{ HashSet } :: import("std/collections/hash-set");
main :: (fn() -> unit)({
  mut(s) := HashSet(String).new();
  _ := s.insert(`a`);
  for(s, x => {
    _ := x.len();
  });
});
export(main);
```

```
error[E0901]: use of moved value: cannot copy what `HashSetIntoIter(String).next` copies (its element), whose type `String` is move-only, and it cannot be moved either: it is a field of another value, and moving it out would leave that value partly moved
```

## Root cause

`HashSetIntoIter.next` (`std/collections/hash-set.yo`) took the element as `entry.0`, a copy
of a field of the map's entry.

## Fixed, 2026-12-28

`next` destructures the entry (`.Some((key, _))`), which moves it. Test:
`tests/collections/hash-set.test.yo`, "HashSet of a move-only type is walked by value, whole
or abandoned". The other collections' value walks were probed with `String` elements and
pass.
