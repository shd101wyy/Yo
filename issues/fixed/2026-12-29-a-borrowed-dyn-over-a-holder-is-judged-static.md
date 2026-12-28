# A `&Dyn(Trait)` made of a value that holds a borrow is refused as `static`

**Severity:** S2

A right program is E0912 since the loan-facts pass decides (#2857): a `&Dyn` of a struct that borrows a local.

## Reproducer

`tests/origins/unsound/dyn-over-a-holder-pos.yo`, in short:

```yo
Src :: trait(give : (fn(self : &Self) -> usize));
K :: struct(c : &str);
impl(K, Src(give : (fn(self : &Self) -> usize)(self.c.len())));
f :: (fn(b : &str) -> usize)({
  k := K(c : b);
  (d : &Dyn(Src)) = dyn(&k);
  d.give()
});
```

With a local `String` whose `as_str()` is in `k`:

```
error[E0912]: Cannot store a reference to `b` in `d`: `d` is declared over `static` (`&Dyn(Src)`), so it may hold only
references that live as long as the program, while `b` is a local of this function
```

## Root cause

The pass gave the hidden type of every `Dyn` the origin `static`: a payload is erased only when it holds nothing that
ends. That is so for a `Dyn` that owns its payload (`Box(Dyn(Trait))`). `dyn(&k)` erases no payload: `k` stays where
it is, and the reference reaches what `k` holds.

## Fix

The hidden type under a `&Dyn` has an elided origin (`_node`, `src/evaluator/loans/relate.yo`), so what
`k` holds is held at `d` too. `dyn-over-a-holder-changed` and `dyn-over-a-holder-outlives` are the refused twins
(E0911).

A `&mut Dyn` keeps the `static` rule: `issues/2026-12-29-a-mut-dyn-of-a-value-that-borrows-is-refused.md`.

A trait that writes an origin keeps the `static` rule: `&Dyn(Give(Option(&(str, static))))` promises a `static` string,
the impl of `k`'s type may give what `k` holds, and nothing compares the two
(`issues/2026-12-29-a-static-in-the-trait-argument-of-a-bound-is-not-compared-with-the-impl.md`). `_writes_origin` asks it
of the trait's members, its associated types and the traits it requires. The programs are
`tests/origins/unsound/dyn-over-a-holder-*`. So a right program is still refused (E0912) when a value that borrows is
made a `&Dyn` of a trait that writes `static` or an origin's name in a member's signature, even where the impl gives just
that. v0.2.95 accepts it.

A struct whose field names the origin of the `&Dyn` still refuses such a value:
`issues/2026-12-29-a-borrowed-dyn-in-a-field-that-names-its-origin-is-refused.md`.

What a method keeps that is called through a `&Dyn` is another matter, and open:
`issues/2026-12-29-safe-programs-that-both-borrow-checkers-accept.md`, section 1.
