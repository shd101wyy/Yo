# `for(set, x => …)` over a `HashSet` of a move-only element is E0901

**Severity:** S2 (a valid program is refused; `for(&set, x => …)` with a `.clone()` is the way around)
**Status:** open
**Found:** 2026-12-28, in v0.2.95 and develop

## Reproducer

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
{ HashSet } :: import("std/collections/hash-set");
main :: (fn() -> unit)({
  mut(names) := HashSet(String).new();
  names.insert(String.from("a"));
  for(names, name => println(name));
});
export(main);
```

```
error[E0901]: use of moved value: cannot copy what `HashSetIntoIter(String).next` copies (its element), whose type `String` is move-only, and it cannot be moved either: it is a field of another value, and moving it out would leave that value partly moved (Yo has no partial moves). Move the whole value instead.
```

## Root cause and fix

`HashSetIntoIter.next` in `std/collections/hash-set.yo` reads the element with `.Some(entry) => .Some(entry.0)`, which
copies. `BTreeSet` takes the pair apart, `.Some((x, _)) => .Some(x)`, and its owning walk works. Write the same here,
with a test that walks a `HashSet(String)` by value.
