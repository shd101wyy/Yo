# The loan pass has no verdict where the type of a function in a field names the origin of the struct

**Severity:** S2

**Status:** fixed in v0.2.98.

`g := k.f` has the type `fn(x : &(String, p)) -> &(String, p)`, where `p` is the origin parameter of the struct. Outside an instance the pass
stopped at the call: "the origin p is not in scope". A body without a verdict that the tree checker does not refuse is accepted without
a word.

No release accepts the program: the tree checker refuses it, and both checkers must accept. It was found while listing what only the
tree checker still refuses, before that checker is deleted (`plans/backlog/LOAN_FACTS_PASS.md` §8.5).

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
{ ArrayList } :: import("std/collections/array-list");
F :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(f : (fn(x : &(String, p)) -> &(String, p)), n : i32));
idp :: (fn(generic(q : Origin), x : &(String, q)) -> &(String, q))(x);
main :: (fn() -> unit)({
  a := String.from("a string long enough for the heap, quite long");
  mut(x) := String.from("x, long enough to be on the heap");
  k := F(a)(f : idp, n : i32(1));
  g := k.f;
  r := g(&x);
  x = String.from("another string that is long enough too");
  println(r);
});
export(main);
```

**Fix.** `_named` (`src/evaluator/loans/derive.yo`): a name that only the type of the called value has is one variable for the call in every
slot, as it was in an instance already.

**Tests.** `tests/origins/unsound/function-field-*`, `dyn-field-over-an-origin`.
