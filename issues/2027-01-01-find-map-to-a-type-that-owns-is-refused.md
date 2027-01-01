# `find_map` to a type that owns is refused

**Severity:** S2: a right program does not compile; the error points into std.

**Status: OPEN.** Found 2027-01-01 by lane borrow-A. In v0.2.98 as well.

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
{ ArrayList } :: import("std/collections/array-list");
main :: (fn() -> unit)({
  mut(xs) := ArrayList(i32).new();
  xs.push(i32(2));
  println(xs.iter().find_map(a => Option(String).Some(a.*.to_string())).unwrap_or(String.new()));
});
export(main);
```

```text
error[E0901]: Cannot match `f(item)` by value: its type `Option(String)` is not implicitly copyable, so a `match` takes it by value and moves it, but it is an element of a collection, which still owns it.
```

## Root cause

Not read to the end. `Iterator.find_map` (`std/prelude.yo`) has `match((f)(item), …)`: the call of the closure is taken for an index of a collection. Its result is a value of its own and can be moved.
