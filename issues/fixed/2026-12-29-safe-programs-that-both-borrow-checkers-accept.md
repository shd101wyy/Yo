# Safe programs with a use after free that both borrow checkers accept

**Severity:** S1

A program must pass the tree checker and the loan-facts pass (`plans/backlog/LOAN_FACTS_PASS.md` §8.5, item 2a). The
programs here have no `unsafe`, read a freed or replaced string, and pass both. They were found on 2026-12-29 by a tester
who only tried to break the pass. v0.2.95 accepts q04, n03b, n03e, z12 and ze1 of the tester's list as well (`yo check`
of each), so they are older than the pass. Target: v0.2.97. A program goes into `tests/origins/unsound/` with its fix.

**Status:** fixed, section 1 but for its second program and section 3 in v0.2.97, the second program of section 1 and section 2 in v0.2.98. The causes and their fixes:

- section 1, a bound or a `Dyn` that spells what its member is given:
  `2026-12-29-a-bound-of-an-elided-origin-is-met-by-a-type-that-keeps-one-origin.md`;
- section 1, a bound that says an associated type: `2026-12-29-a-bounds-associated-type-does-not-say-what-its-value-holds.md`;
- section 2: a pair of two opaque positions is an equality, unless the hidden type is known and has no cell
  (`may_hide_a_cell`, `src/evaluator/loans/relate.yo`), or the source is an origin of the body's signature. An opaque result of a call is one with the opaque
  arguments that it holds. Tests: `tests/origins/unsound/opaque-*`;
- section 3: `2026-12-29-a-static-in-the-trait-argument-of-a-bound-is-not-compared-with-the-impl.md`.

## 1. A loan given to a method of a bound, a `Dyn` or an `Impl` is not tied to the value that keeps it

A trait `Sink2(T)` has a method that takes a `T`, and an impl keeps it. A function that knows the value by its trait
alone gives it a loan that ends, and the caller is not told. The forms:

- a bound that spells the argument, `where(S <: Sink2(Option(&str)))`, with `&S` or `&mut S`, with an elided origin (the
  first program) or with an origin parameter (`Option(&(str, q))`);
- a bound that says the argument with a type variable in an associated type, `where(S <: Bag(Item := T))`, and a member
  that takes `Self.Item` (the second program);
- `&Dyn(Sink2(Option(&str)))`, called where it was made (the third program) or passed to a function;
- `&Impl(Sink2(Option(&str)))`.

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
Sink2 :: (fn(comptime(T) : Type) -> comptime(Trait))(trait(put : (fn(self : &mut Self, v : T) -> unit)));
K :: (fn(comptime(T) : Type) -> comptime(Type))(struct(c : Option(T)));
impl(
  generic(T : Type),
  K(T),
  Sink2(T)(
    put : (fn(self : &mut Self, v : T) -> unit)({
      self.c = .Some(v);
    })
  )
);
feed :: (fn(generic(S : Type), s : &mut S, v : &str, where(S <: Sink2(Option(&str)))) -> unit)(s.put(.Some(v)));
main :: (fn() -> unit)({
  mut(k) := K(Option(&str))(c : .None);
  {
    b := String.from("hello heap string");
    feed(&mut k, b.as_str());
  };
  match(k.c, .Some(.Some(s)) => println(s), _ => ());
});
export(main);
```

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
Bag :: trait(Item : Type, put : (fn(self : &mut Self, v : Self.Item) -> unit));
K :: (fn(comptime(T) : Type) -> comptime(Type))(struct(c : Option(T)));
impl(
  generic(T : Type),
  K(T),
  Bag(
    Item : T,
    put : (fn(self : &mut Self, v : T) -> unit)({
      self.c = .Some(v);
    })
  )
);
go :: (fn(generic(S : Type, T : Type), s : &mut S, v : T, where(S <: Bag(Item := T))) -> unit)(s.put(v));
main :: (fn() -> unit)({
  mut(x) := String.from("hello heap string");
  mut(k) := K(&str)(c : .None);
  r := x.as_str();
  go(&mut k, r);
  x = String.from("o");
  match(k.c, .Some(s) => println(s), .None => ());
});
export(main);
```

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
{ Cell } :: import("std/sync/cell");
Sink2 :: (fn(comptime(T) : Type) -> comptime(Trait))(trait(put : (fn(self : &Self, v : T) -> unit)));
K :: (fn(comptime(T) : Type, where(T <: Copy)) -> comptime(Type))(struct(c : Cell(Option(T))));
impl(
  generic(T : Type),
  where(T <: Copy),
  K(T),
  Sink2(T)(
    put : (fn(self : &Self, v : T) -> unit)({
      self.c.set(.Some(v));
    })
  )
);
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

**Cause.** In `feed` the loan of `v` is one origin and the bound's `Option(&str)` another, and nothing in the signature
says that one goes into what `s` holds. An elided position of a bound is a loan lent for one call, and an impl that keeps
it does not meet the bound for a value that lives longer. So the call has to ask, for each member of the trait, how the
impl's member relates its parameter to `Self`: the rule that the slot of a closure has (LOAN_FACTS_PASS §6.3). For the
second program the bound's associated type has to be read for the parameters of a member as well
(`issues/fixed/2026-12-29-a-bounds-associated-type-does-not-say-what-its-value-holds.md` has its other half).

## 2. An opaque value that is moved forgets what its hidden cell may get

A closure that captures `&c`, `c` a `Cell(Option(&str))`, is moved to another name. A borrow put into `c` afterwards is
not seen at the moved closure. The same with a generator, a future and a coroutine in place of the closure.

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
{ Cell } :: import("std/sync/cell");
main :: (fn() -> unit)({
  c := Cell(Option(&str)).new(.None);
  (f : Impl(Fn() -> usize)) = ({ &c }() => match(
    c.get(),
    .Some(s) => {
      println(s);
      s.len()
    },
    .None => usize(0)
  ));
  h := f;
  {
    s := String.from("hello heap string");
    c.set(.Some(s.as_str()));
  };
  println(`${h()}`);
});
export(main);
```

**Cause.** A move relates the origins of the two types with their variance. A cell makes a position invariant, and the
hidden type of an opaque value is not looked into, so its position is taken as covariant (`src/evaluator/loans/relate.yo`).
A position of an opaque type is invariant unless the hidden type is known and has no cell.

## 3. An `Impl(...)` result that says `static` in a trait's argument

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
Give :: (fn(comptime(T) : Type) -> comptime(Trait))(trait(give : (fn(self : &Self) -> T)));
K :: (fn(comptime(T) : Type, where(T <: Copy)) -> comptime(Type))(struct(c : T));
impl(generic(T : Type), where(T <: Copy), K(T), Give(T)(give : (fn(self : &Self) -> T)(self.c)));
mk :: (fn(v : &str) -> Impl(Give(Option(&(str, static)))))(K(Option(&str))(c : .Some(v)));
main :: (fn() -> unit)({
  mut(x) := String.from("hello heap string");
  r := {
    k := mk(x.as_str());
    k.give()
  };
  x = String.from("o");
  match(r, .Some(s) => println(s), .None => ());
});
export(main);
```

**Cause.** `issues/fixed/2026-12-29-a-static-in-the-trait-argument-of-a-bound-is-not-compared-with-the-impl.md`. Closed.
