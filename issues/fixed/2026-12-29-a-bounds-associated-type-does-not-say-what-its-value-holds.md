# What a bound says of an associated type is lost in the generic function

**Severity:** S1

**Status:** fixed in v0.2.98.

`where(S <: Mk(U := Option(T)))` says that a `Self.U` is an `Option(T)`. The loan-facts pass reads a member that takes
`Self.U` without that, so a value that holds a `T` goes into `s` and nothing relates the two. The caller then keeps a
borrow it was not told of: a use after free.

In v0.2.96 the tree checker refuses the program (E0923), and a program must pass both checkers
(`plans/backlog/LOAN_FACTS_PASS.md` §8.5, item 2a). The pass alone accepts it.

## Reproducer

`tests/origins/unsound/associated-type-of-a-bound-carries-a-borrow.yo`:

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
Mk :: trait(U : Type, mk : (fn(self : &Self) -> Self.U), keep : (fn(self : &mut Self, u : Self.U) -> unit));
S1 :: (fn(comptime(T) : Type) -> comptime(Type))(struct(c : Option(T)));
impl(
  generic(T : Type),
  S1(T),
  Mk(
    U : Option(T),
    mk : (fn(self : &Self) -> Option(T))(.None),
    keep : (fn(self : &mut Self, u : Option(T)) -> unit)({
      self.c = u;
    })
  )
);
go :: (fn(generic(S : Type, T : Type), s : &mut S, v : T, where(S <: Mk(U := Option(T)))) -> unit)({
  s.keep(.Some(v));
});
main :: (fn() -> unit)({
  mut(x) := String.from("hello heap string");
  mut(k) := S1(&str)(c : .None);
  r := x.as_str();
  go(&mut k, r);
  x = String.from("o");
  match(k.c, .Some(s) => println(s), .None => ());
});
export(main);
```

## Root cause

`src/evaluator/loans/relate.yo` read the associated types that a bound names only for what a member gives. A type variable `T` in
`Item := T` got what the bounded value holds, and nothing went the other way.

## Fix (v0.2.98)

Where a member of the trait takes the associated type (`put(self : &mut Self, v : Self.Item)`, or a function that gives one), the
bounded value takes what the variable holds (`taken_associated`; `bound_flows` for a signature, `_variable_edges` for the `where` of an
impl). A trait whose members only give it, as `Iterator`, ties nothing more. Where the impl says from which of its positions the
type comes, it is these alone.

The same program with `Item := T` and `put(v)` was accepted by both checkers
(`2026-12-29-safe-programs-that-both-borrow-checkers-accept.md`, section 1). Tests: `tests/origins/unsound/associated-type-of-a-bound-*`.
