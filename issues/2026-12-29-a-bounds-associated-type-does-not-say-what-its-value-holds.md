# What a bound says of an associated type is lost in the generic function

**Severity:** S1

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

## Root cause and direction

`src/evaluator/loans/relate.yo` reads the associated types a bound names only for the member's result. It has to read
them for the parameters as well.
