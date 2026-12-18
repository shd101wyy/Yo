# `HashMap.extend` over entries with a move-only value is E0901 "cannot copy `e.1`"

**Severity:** S2 — `extend` is the documented way to merge entries into a map, and it did not compile for a `HashMap(K, String)` (or any move-only `V`): the error is raised inside std at `self.insert(e.0, e.1)` and names a field the caller never wrote.

- Filed: 2026-12-17 by lane `v91-std-filler`, found while writing `BTreeMap.extend`.
- Status: fixed in the same commit that filed it.

## Reproducer

`tmp/fixme.yo`:

```yo
{ HashMap } :: import("std/collections/hash-map");
{ ArrayList } :: import("std/collections/array-list");
{ String } :: import("std/string");
main :: (fn() -> unit)({
  mut(m) := HashMap(i32, String).new();
  mut(l) := ArrayList(Tuple(i32, String)).new();
  l.push((i32(9), `z`));
  m.extend(l);
});
export(main);
```

```text
error[E0901]: use of moved value: cannot copy `e.1`, whose type `String` is move-only, and it cannot be moved either: it is a field of another value, and moving it out would leave that value partly moved (Yo has no partial moves). Move the whole value instead.
    --> tmp/fixme.yo:8:4
    |
  8 |   m.extend(l);
    |    ^

note: raised here, inside the standard library
    --> std/collections/hash-map.yo:893:29
    |
893 |           self.insert(e.0, e.1);
```

## Root cause

`extend` bound each yielded entry as `.Some(e)` and passed `e.0` and `e.1` to `insert`: two field moves out of one tuple, which Yo rejects for a move-only element (no partial moves). The generic body is checked at each instantiation, so a `Copy` value type (every existing test) never saw it.

## Fix

The entry is destructured whole, `.Some((k, v)) => self.insert(k, v)`, which moves both fields at once. `BTreeMap.extend` (new in the same change) is written the same way.

## Test

`tests/move-only-collections.test.yo`: "HashMap.extend moves entries with a move-only value in".
