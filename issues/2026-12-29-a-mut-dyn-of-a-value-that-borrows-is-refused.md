# A `&mut Dyn(Trait)` made of a value that holds a borrow is refused as `static`

**Severity:** S2

`dyn(&mut k)`, where `k` holds a borrow of a local, is E0912 since the loan-facts pass decides (#2857). The program is
right, and v0.2.95 accepts it. The `&Dyn` form was repaired
(`issues/fixed/2026-12-29-a-borrowed-dyn-over-a-holder-is-judged-static.md`), the `&mut` form was not.

## Reproducer

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
Src :: trait(give : (fn(self : &mut Self) -> usize));
K :: struct(c : &str, n : usize);
impl(
  K,
  Src(
    give : (fn(self : &mut Self) -> usize)({
      self.n = (self.n + usize(1));
      self.c.len() + self.n
    })
  )
);
ask :: (fn(d : &mut Dyn(Src)) -> usize)(d.give());
main :: (fn() -> unit)({
  b := String.from("hello heap string");
  mut(k) := K(c : b.as_str(), n : usize(0));
  println(`${ask(dyn(&mut k))}`);
});
export(main);
```

```
error[E0912]: Cannot keep a reference to `b` in `k`: its type is declared over `static`, so it takes only references that
live as long as the program, while `b` is a local of this function, whose storage ends with the call.
```

## What to write instead

A parameter `d : &mut Impl(Src)`, called with `ask(&mut k)`.

## Root cause

The pass gives the hidden type under a `&mut Dyn` the origin `static`. With an elided origin, as under a `&Dyn`, right
code is refused elsewhere: what stands under a `&mut` is invariant, so `&mut self.b.*` of a `Box(Dyn(Speak))`, whose
payload holds nothing that ends, does not fit a result `&mut Dyn(Speak)` (`tests/spliced-call-runs-once.test.yo`,
`view_mut`, E0923).

## Direction (v0.2.97)

Nothing can replace the value under a `&mut Dyn`: `replace`, `swap` and an assignment of the whole need a sized type. So
the hidden position may be shortened where one `&mut Dyn` goes into another, as Rust does at the coercion: a flow and not
an equality. What a member can store is another matter: `Dyn(Sink(&str))` has a `put(self : &mut Self, v : &str)` that
keeps its argument. That loan needs a place of its own, which is the trait's argument: give `Dyn(Tr(A))` the positions of
`A`, invariant, beside the hidden one, and relate them at `dyn(&mut k)` to what `k`'s impl of `Tr` writes there. The same
positions let the pass see the stores of section 1 of
`issues/2026-12-29-safe-programs-that-both-borrow-checkers-accept.md` through a `Dyn`, and compare a trait's argument that
says `static` (`issues/2026-12-29-a-static-in-the-trait-argument-of-a-bound-is-not-compared-with-the-impl.md`), so the
exception for a trait that writes an origin goes away with them.
