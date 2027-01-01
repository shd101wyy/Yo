# A `match` on the call of a generic closure with an owning result is refused

**Severity:** S2: a right program does not compile; with `xs.iter().find_map(…)` the error points into std.

**Status: FIXED** in v0.2.99 (2027-01-01). Found 2027-01-01 by lane borrow-A. In v0.2.98 as well.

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

`_scrutinee_is_projection` (src/evaluator/exprs/match.yo) decides whether a `match` or a destructuring reads a place of another value. It took every call whose callee is a run-time variable for an index `xs(i)`, and a local closure, an `Impl(Fn)` parameter and a function pointer are run-time variables too: each of them was refused.

## Fix

It asks the evaluated scrutinee: an index has the type of its element's place (`expr_info_index_trait_ptr_type`), a call has none. The result of a call is a temporary that owns its value, and the arms take it.

Tests: `tests/closure.test.yo`, "a match on the call of a local closure takes the result", "find_map with a result that owns" and "an element of a collection is not taken by a match".
