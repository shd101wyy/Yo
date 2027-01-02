# What an `Impl(...)` parameter hides was assumed harmless in the body of the call too

**Severity:** S1: a program without `unsafe` reads freed memory, and `yo check` says nothing.

**Fixed:** v0.2.100, before any release had it. Programs: `tests/origins/unsound/impl-parameter-*.yo`, each with its right twin.

**Found:** 2027-01-02, by a reading of the borrow pass between the merges of v0.2.100. v0.2.99 refuses the first program (E0923).

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
{ Cell } :: import("std/sync/cell");
Src :: trait(give : (fn(self : &Self) -> unit));
Holder :: struct(c : Cell(Option(&str)));
impl(Holder, Src(give : (fn(self : &Self) -> unit)(match(self.c.get(), .Some(s) => println(s), .None => ()))));
erased :: (fn(k : &Impl(Src)) -> &Dyn(Src))(dyn(&k.*));
main :: (fn() -> unit)({
  k := Holder(c : Cell(Option(&str)).new(.None));
  d := erased(&k);
  {
    b := String.from("what the cell borrows, long enough to be on the heap");
    k.c.set(.Some(b.as_str()));
  };
  d.give();
});
export(main);
```

`&Dyn(Src)` shows no origin for what the cell may borrow, so the erasure is an error for a `Holder`. It was accepted. So was a result that leaves as `static` and borrows a text that ends:

```yo ignore
kept :: (fn(f : Impl(Fn() -> &str)) -> &(str, static))(f());
```

## Root cause

A function with an `Impl(...)` parameter is judged twice: where it is defined, with the hidden type open, and once for each call, in the instance that the call runs, with the type the call gives. Since v0.2.100 the first judgement assumes that the open type has no cell and borrows nothing that ends, and the second is there to answer for it.

The second made the second assumption too. An instance reads its origin positions from the definition's signature, where the `Impl(...)` is still open, and `_enter_unknown_hidden` looked there and not at whose body it was. With `static` known for what `k` hides, neither the erasure nor the result was an error.

## Fix

What may be assumed is bound to the bodies that never run. `_hidden_by_each_call` (`yir-build/build.yo`) gives the ids of the open `Impl(...)` that keep a body from ever running: those of the parameters of a definition, and those which an instance got from the definition around its call (`outer` calls `erased` with its own open `k`). Every reader asks for an id of that list: `_enter_unknown_hidden` (`yir-build/walk.yo`) and `_has_no_cell` (`loans/relate.yo`), which was a switch for every open `Impl(...)` of the program before. In a body that runs the list is empty.
