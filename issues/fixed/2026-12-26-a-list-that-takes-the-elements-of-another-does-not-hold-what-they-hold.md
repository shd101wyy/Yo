# A list that takes the elements of another does not hold what they hold

**Severity:** S1: safe code reads a local whose block has ended, and `yo check` accepts it.

**Status:** Fixed in v0.2.96: the loan-facts pass decides (`plans/backlog/LOAN_FACTS_PASS.md` §8.5, item 2) and refuses it. Tests: `tests/origins/facts/review/append-of-references.yo` (E0911), `tests/origins/facts/review/extend-from-slice-of-references.yo` (E0911).

Found on 2026-12-26 by lane loans-solve, reading the programs that the loans pass refuses alone. The tree checker of
a8a5ce41d6 accepts both; the pass refuses both (E0911, rule C1, at the lend of `x`).

## Reproducer

`tests/origins/facts/review/append-of-references.yo` (`append`) and `extend-from-slice-of-references.yo`
(`extend_from_slice`):

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
main :: (fn() -> unit)({
  y := i32(1);
  mut(h) := ArrayList(&i32).new();
  h.push(&y);
  {
    x := i32(7);
    mut(z) := ArrayList(&i32).new();
    z.push(&x);
    h.append(&mut z);
  };
  println(&h(usize(1)).*);
});
export(main);
```

`yo check` exits 0 for both. Compiled with `--sanitize address --optimize 0 --cc clang` and run, both report:

```text
ERROR: AddressSanitizer: stack-use-after-scope
```

`h.push(z(usize(0)))` in the place of the call is refused (E0911), and so is `h.push(&x)`.

## Root cause

The two members are `append : (fn(self : &mut Self, other : &mut Self) -> unit)` and
`extend_from_slice : (fn(self : &mut Self, s : &[T]) -> unit)`. At the call `lend_through`
(`src/evaluator/calls/function.yo`) joins into a `&mut` holder what the other arguments LEND. `other` lends `z`, whose
elements hold the loan of `x`, and the loan that is held behind the lent place is not joined.
`issues/fixed/2026-12-22-a-list-over-static-takes-a-local-reference-inside-another-value.md` is the same call on a list declared
over `static`.

## Fix direction

The loans pass relates the positions of `other` and `self` as the signature does (one `Self`, one `T`), so B4 closes
this.
