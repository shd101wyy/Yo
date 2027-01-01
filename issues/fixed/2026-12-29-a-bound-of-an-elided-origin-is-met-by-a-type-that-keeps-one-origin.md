# A bound of an elided origin is met by a type that keeps one origin

**Severity:** S1

**Status:** fixed in v0.2.97.

`Sink(&String)` in a bound or in a `Dyn` elides the origin of the item, so each call of `put` may give a reference of
another origin. `K(T)` with `impl(generic(T : Type), K(T), Sink(T)(put : ... self.r = .Some(v)))` keeps the item as its
`T`, and at `T := &String` that is ONE origin. The type meets the bound, a reference to a local goes in through it, and
is read through `K` after the local is gone: a use after free (ASan: heap-use-after-free).

## Reproducer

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
feed :: (fn(d : &Dyn(Sink2(&String)), v : &String) -> unit)(d.put(v));
main :: (fn() -> unit)({
  k := K(&String)(c : Cell(Option(&String)).new(.None));
  {
    b := String.from("hello heap string");
    feed(dyn(&k), &b);
  };
  match(k.c.get(), .Some(s) => println(s), .None => ());
});
export(main);
```

Both borrow checkers accepted it, in v0.2.96 as in v0.2.95. The programs are `tests/origins/unsound/any-of-a-bound-*.yo`:

| Where the bound stands | Program | v0.2.96 |
| --- | --- | --- |
| a `&Dyn(...)`, an argument or a local | `-a-dyn-argument`, `-a-local-dyn`, and both `-of-an-option` | accepted |
| a `&mut Dyn(...)` | `-a-mut-dyn`, `-a-mut-dyn-of-an-option`, `-a-local-mut-dyn-of-an-option` | E0908 for another reason (`issues/fixed/2026-12-09-a-box-dyn-iterator-over-a-generic-iterator-that-owns-data-is-e0908.md`); E0923 since v0.2.100 |
| an `&Impl(...)` parameter | `-an-impl-parameter` | accepted |
| a `Dyn` that names an origin of the callee, `&Dyn(Sink(&(str, p)))` | `-a-dyn-over-a-declared-origin` | accepted |
| the `where` of a function | `-a-parameter`, `-a-declared-origin` | E0923, in the body of the callee |

## Root cause

O7-b has the rule: an impl that ties an origin which the bound leaves fresh at each call does not meet the bound
(`_o7b_impl_tie`, `src/evaluator/values/impl.yo`). It compares the origins that the impl SPELLS. `K(T)` spells none: the
origin comes in with the type variable. `static` is not compared either. It is the parameter half of
`2026-12-29-a-static-in-the-trait-argument-of-a-bound-is-not-compared-with-the-impl.md`, whose half is what comes OUT.

The evaluator cannot judge it: after `S <: Sink(R)` with `R := &String` a bound that was written over a type variable, which is
right, has the text of one that was written with the origin elided. The definition's signature still tells them apart, and
that is what the loan-facts pass reads.

## Fix (v0.2.97)

`ties_of` (`src/evaluator/loans/ties.yo`) compares each position of the trait's arguments in the bound with the one that the impl
gives. Where the bound elides an origin that the argument takes in, the position of the type which the impl puts it in
is one that any caller fills. The loan-facts pass then treats it as what a caller lends for one call: it may not come to be in
anything that lives on (rule N5, E0923). It is asked at each bounded variable of a call (`_impl_ties`), where a value goes behind
an `Impl(...)` (`_behind_impl`) and at a `dyn(...)` (`_erase`, `src/evaluator/loans/derive.yo`).

In a `Dyn` an origin that the callee declares (`&Dyn(Sink(&(str, p)))`) counts as any origin too. The type `Dyn` has one position
for all that it hides, so nothing says that what goes in under `p` is what the hidden value may keep. That refuses a right program:
a `Dyn` over a cell of `&(str, p)` that is given a `&(str, p)`. It ends when a `Dyn` carries the positions of its trait's arguments.
