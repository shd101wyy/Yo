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

The hidden type under a `&Dyn` or `&mut Dyn` has an elided origin (`_node`, `src/evaluator/loans/relate.yo`), so what
`k` holds is held at `d` too. `dyn-over-a-holder-changed` and `dyn-over-a-holder-outlives` are the refused twins
(E0911).

What a method keeps that is called through a `&Dyn` is another matter, and open:
`issues/2026-12-29-a-loan-given-to-a-bounds-method-is-not-tied-to-the-value-that-keeps-it.md`.
