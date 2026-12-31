# The loan pass does not tie an origin that a bound says a member gives

**Severity:** S2

**Status:** fixed in v0.2.98.

With `S <: Give(Option(&(str, q)))` a member gives what the `S` holds as a `q`. The loan pass knew nothing of it at the call, so the result
of `get2` held the loan of `d` alone.

No release accepts the program: the tree checker refuses it, and both checkers must accept. It was found while listing what only the
tree checker still refuses, before that checker is deleted (`plans/backlog/LOAN_FACTS_PASS.md` §8.5).

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
Give :: (fn(comptime(T) : Type) -> comptime(Trait))(trait(give : (fn(self : &Self) -> T)));
K :: (fn(comptime(T) : Type, where(T <: Copy)) -> comptime(Type))(struct(c : T));
impl(generic(T : Type), where(T <: Copy), K(T), Give(T)(give : (fn(self : &Self) -> T)(self.c)));
get2 :: (fn(generic(S : Type, q : Origin), s : &S, d : &(str, q), where(S <: Give(Option(&(str, q))))) -> Option(&(str, q)))(s.give());
main :: (fn() -> unit)({
  mut(x) := String.from("a string long enough for the heap, quite long");
  y := String.from("y, long enough to be on the heap");
  k := K(Option(&str))(c : .Some(x.as_str()));
  r := get2(&k, y.as_str());
  x = String.from("another string that is long enough too");
  match(r, .Some(s) => println(s), .None => ());
});
export(main);
```

**Cause.** `named_stores` (`src/evaluator/loans/ties.yo`) read the origins that a bound names in what a member takes, and not those in what
it gives.

**Fix.** `_names_given` reads them out of a member's result, what it writes through a parameter, what it calls a parameter with, and an
associated type. What the bounded value holds flows into the origin: at the call, in the body as known, in the `where` of an impl, and at
the call of the member itself (`_named_gives`, `src/evaluator/loans/derive.yo`).

**Tests.** `tests/origins/unsound/origin-of-a-bound-is-*`, `origin-of-a-bound-goes-into-a-list`, `origin-of-an-associated-type-is-handed-out`,
`origin-of-a-bound-beside-the-members-own-pos`.
