# A `&Dyn(Trait)` of a value with a borrow in a cell, or of a generator with a borrow, is refused as `static`

**Severity:** S3

## What is left (2026-12-31)

`dyn(&k)` and `dyn(&mut k)` of a value that holds a borrow are accepted since v0.2.99 (`plans/backlog/LOAN_FACTS_PASS.md`
§6.3a). E0912 stays for three kinds of value, and a right program with one is refused:

- one whose borrow is in a cell or behind a `&mut`:

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
{ Cell } :: import("std/sync/cell");
Src :: trait(give : (fn(self : &Self) -> usize));
C :: struct(c : Cell(Option(&str)));
impl(C, Src(give : (fn(self : &Self) -> usize)(match(self.c.get(), .Some(s) => s.len(), .None => usize(0)))));
main :: (fn() -> unit)({
  b := String.from("hello heap string");
  k := C(c : Cell(Option(&str)).new(.None));
  (d : &Dyn(Src)) = dyn(&k);
  k.c.set(.Some(b.as_str()));
  println(`${d.give()}`);
});
export(main);
```

- a generator whose frame holds a borrow (`(d : &mut Dyn(Iterator(Item := usize))) = dyn(&mut g)`), because nothing says that
  its frame has no cell. The captures of the literal would say it;
- a value with borrows of two origins behind a `&mut Dyn`, because a member may put one into the other.

The wrong twins are `tests/origins/unsound/dyn-ref-cell-filled-later.yo`, `dyn-ref-cell-filled-by-a-call.yo` and
`dyn-ref-generator.yo`. The tree checker accepts the first two.

What follows is the issue as it was filed.


`dyn(&k)` and `dyn(&mut k)`, where `k` holds a borrow of a local, are E0912 since the loan-facts pass decides (#2857).
The programs are right, and v0.2.95 accepts them.

## The reproducer, accepted since v0.2.99

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
Src :: trait(give : (fn(self : &Self) -> usize));
K :: struct(c : &str);
impl(K, Src(give : (fn(self : &Self) -> usize)(self.c.len())));
main :: (fn() -> unit)({
  b := String.from("hello heap string");
  k := K(c : b.as_str());
  (d : &Dyn(Src)) = dyn(&k);
  println(`${d.give()}`);
});
export(main);
```

```
error[E0912]: Cannot store a reference to `b` in `d`: `d` is declared over `static` (`&Dyn(Src)`), so it may hold only
references that live as long as the program, while `b` is a local of this function, whose storage ends with the call.
```

## What to write instead

A parameter `d : &Impl(Src)`, called with `&k`, or `d : &mut Impl(Src)`, called with `&mut k`. A list of such references
of different types has no other form: let the values own their data.

## Root cause

The pass gives the hidden type of every `Dyn` the origin `static` (`_node`, `src/evaluator/loans/relate.yo`): a payload is
erased only when it holds nothing that ends. That is so for a `Dyn` that owns its payload (`Box(Dyn(Trait))`). `dyn(&k)`
erases no payload: `k` stays where it is, and the reference reaches what `k` holds.

## What was tried and taken back before v0.2.96

Branch `v0296/borrowed-dyn` gives the hidden type under a reference an elided origin. Each step refused or accepted
something else wrongly:

- `&Dyn(Give(Option(&(str, static))))` was accepted over a `K` whose impl gives what `k` holds: a use after free
  (`issues/fixed/2026-12-29-a-static-in-the-trait-argument-of-a-bound-is-not-compared-with-the-impl.md`). A trait that writes an
  origin had to keep the `static` rule.
- `&mut self.b.*` of a `b : Box(Dyn(Speak))` as a result `&mut Dyn(Speak)` was E0923
  (`tests/spliced-call-runs-once.test.yo`, `view_mut`): below a `&mut` the hidden origin is invariant.
- `add :: (fn(generic(o : Origin), l : &mut ArrayList(&(Dyn(Src), o)), d : &(Dyn(Src), o)) -> unit)(l.push(d))` was E0923:
  the hidden origins of `l`'s element and of `d` are elided each for itself. When the reference names an origin
  parameter, the hidden origin is that one, as Rust's default is for `&'a dyn Trait`. When it names a place,
  `-> &(Dyn(Src), d)`, it has to be what stands under that place too. A type does not say which of the two a name is.

The programs of that branch, `tests/origins/unsound/dyn-over-a-holder-*`, and the three above are the tests of the fix.

## Direction, as it was before the fix

Nothing can replace the value under a `&mut Dyn`: `replace`, `swap` and an assignment of the whole need a sized type. So
the hidden position may be shortened where one `&mut Dyn` goes into another, as Rust does at the coercion: a flow and not
an equality. What a member can store is another matter: `Dyn(Sink(&str))` has a `put(self : &mut Self, v : &str)` that
keeps its argument. That loan needs a place of its own, which is the trait's argument: give `Dyn(Tr(A))` the positions of
`A`, invariant, beside the hidden one, and relate them at `dyn(&mut k)` to what `k`'s impl of `Tr` writes there. The same
positions let the pass see the stores of section 1 of
`issues/fixed/2026-12-29-safe-programs-that-both-borrow-checkers-accept.md` through a `Dyn`, and compare a trait's argument that
says `static` (`issues/fixed/2026-12-29-a-static-in-the-trait-argument-of-a-bound-is-not-compared-with-the-impl.md`).
