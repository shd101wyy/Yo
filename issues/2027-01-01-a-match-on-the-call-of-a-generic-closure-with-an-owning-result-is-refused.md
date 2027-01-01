# A `match` on the call of a generic closure with an owning result is refused

**Severity:** S2: a right program does not compile; with `xs.iter().find_map(…)` the error points into std.

**Status: OPEN.** Found 2027-01-01 by lane borrow-A. In v0.2.98 as well.

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
h :: (fn(generic(F : Type), f : F, where(F <: (FnMut(item : i32) -> Option(String)))) -> String)({
  mut(g) := f;
  match(g(i32(2)), .Some(s) => s, .None => String.new())
});
main :: (fn() -> unit)({
  println(h(a => Option(String).Some(a.to_string())));
});
export(main);
```

```text
error[E0901]: Cannot match `g(i32(2))` by value: its type `Option(String)` is not implicitly copyable, so a `match` takes it by value and moves it, but it is an element of a collection, which still owns it.
```

`xs.iter().find_map(a => Option(String).Some(a.*.to_string()))` is the same refusal inside `Iterator.find_map`. With the result bound first, `r := g(i32(2)); match(r, …)`, it compiles.

## Root cause

Not read to the end: the call of a local whose type is a type variable is taken for an index of a collection. Its result is a value of its own and can be moved.
