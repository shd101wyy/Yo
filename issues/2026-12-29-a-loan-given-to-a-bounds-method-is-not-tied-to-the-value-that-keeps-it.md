# A loan given to a method of a bound, a `Dyn` or an `Impl` is not tied to the value that keeps it

**Severity:** S1

A trait `Sink2(T)` has a method that takes a `T`, and an impl keeps it. A function that knows the value by its trait
alone and says `T` with an elided origin gives it a loan that ends, and the caller is not told: a use after free. The
tree checker and the loan-facts pass both accept all four forms.

- a bound that spells the argument: `where(S <: Sink2(Option(&str)))`, with `&S` or `&mut S` (below);
- `&Dyn(Sink2(Option(&str)))`, called where it was made or passed to a function;
- `&Impl(Sink2(Option(&str)))`.

## Reproducer

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
Sink2 :: (fn(comptime(T) : Type) -> comptime(Trait))(trait(put : (fn(self : &mut Self, v : T) -> unit)));
K :: (fn(comptime(T) : Type) -> comptime(Type))(struct(c : Option(T)));
impl(generic(T : Type), K(T), Sink2(T)(put : (fn(self : &mut Self, v : T) -> unit)({ self.c = .Some(v); })));
feed :: (fn(generic(S : Type), s : &mut S, v : &str, where(S <: Sink2(Option(&str)))) -> unit)(s.put(.Some(v)));
main :: (fn() -> unit)({
  mut(k) := K(Option(&str))(c : .None);
  { b := String.from("hello heap string"); feed(&mut k, b.as_str()); };
  match(k.c, .Some(.Some(s)) => println(s), _ => ());
});
export(main);
```

Through a `&Dyn`:

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
{ Cell } :: import("std/sync/cell");
Sink2 :: (fn(comptime(T) : Type) -> comptime(Trait))(trait(put : (fn(self : &Self, v : T) -> unit)));
K :: (fn(comptime(T) : Type, where(T <: Copy)) -> comptime(Type))(struct(c : Cell(Option(T))));
impl(generic(T : Type), where(T <: Copy), K(T), Sink2(T)(put : (fn(self : &Self, v : T) -> unit)({ self.c.set(.Some(v)); })));
main :: (fn() -> unit)({
  k := K(Option(&str))(c : Cell(Option(Option(&str))).new(.None));
  (d : &Dyn(Sink2(Option(&str)))) = dyn(&k);
  {
    b := String.from("hello heap string");
    d.put(.Some(b.as_str()));
  };
  match(k.c.get(), .Some(.Some(s)) => println(s), _ => ());
});
export(main);
```

`yo check` accepts both.

## Root cause and direction

In `feed` the loan of `v` is an elided origin of its own, and the bound's `Option(&str)` another: nothing in the
signature says that one goes into what `s` holds. A bound's elided position is a loan lent for one call. An impl that
keeps it does not meet the bound for a value that lives longer. So the call has to ask, for each member of the trait,
how the impl's member relates its parameter to `Self`; it is the rule that the slot of a closure has
(`plans/backlog/LOAN_FACTS_PASS.md` §6.3).
