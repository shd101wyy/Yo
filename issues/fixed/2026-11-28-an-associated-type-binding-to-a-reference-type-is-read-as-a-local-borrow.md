# An associated-type binding to a reference type is read as a local borrow: `Iterator(Item := &A)` is "Expected identifier for associated type label"

**Severity:** S3 (S2 as a G-1/C-1 blocker, audit #2215) — a correct bound is rejected; the type-function spelling `Item := _RefTo(A)` (`_RefTo :: (fn(comptime(A) : Type) -> comptime(Type))(&A)`) is the workaround `std/prelude.yo`'s `Iterator.cloned()` / `copied()` use.

Filed 2026-11-28 by the `v81-s3` lane while adding `Iterator.cloned()` and `copied()` (STD_RUST_ALIGNMENT §3.5), on the installed v0.2.80 seed with the tree std.

## Reproducer

`issues/repros/2026-11-28-an-associated-type-binding-to-a-reference-type-is-read-as-a-local-borrow.yo`:

```yo
{ ArrayList } :: import("std/collections/array-list");
first_of :: (fn(generic(A : Type), forall(I : Type), sink(it) : I, where(I <: Iterator(Item := &A), A <: Copy)) -> Option(A))({
  mut(i) := it;
  match(i.next(), .Some(r) => .Some(r.*), .None => .None)
});
main :: (fn() -> unit)({
  mut(xs) := ArrayList(i32).new();
  xs.push(i32(7));
  x := first_of(xs.iter());
  assert(x.unwrap() == i32(7), "first");
});
export(main);
```

```text
error: Expected identifier for associated type label, got:
__yo_imm(Item)
  --> tmp/r1/assoc.yo:2:96
```

`Item := (&A)` gives the same error.

## Root cause

The decision-42 slot rewrite in `src/expr.yo` (the `_BorrowSigil` block, `y := &place` → `__yo_imm(y) := place`)
fires on every `:=` whose right side is a borrow sigil, including an associated-type binding inside a trait
application's arguments. `Iterator(Item := &A)` reaches `src/evaluator/calls/trait-type.yo` as
`Iterator(__yo_imm(Item) := A)`, whose label is not an atom.

## Fix

Fixed 2026-12-01 in v0.2.83 (lane `v83-coro-audit`, audit #2215 finding 4, which rated it S2: it blocked every
`Yield := &T`, `Return := &T` and `Item := &T` slot of G-1 and C-1, 12 of the then 110 programs of
`tests/generators/corpus/`).

The rewrite now fires only where `y := &place` is a statement. `_borrow_spelling_rewrite` (`src/expr.yo`) no longer
rewrites a `:=` node by itself; it rewrites a `begin` block's statements (`_bs_local_borrow_stmt`, which also strips a
`mut(y)` / `thread_local(y)` marker first, as the binder pass would), and `desugar_if_calls` rewrites a root it is
handed (a module statement, a derive's or a macro's expansion), the walk below being `_desugar_walk`. A `:=` in a call's
arguments, `Iterator(Item := &A)`, `Coroutine(R)(Yield := &T)`, is left alone, so `&A` is the reference type.

Test: `tests/borrow-spelling.test.yo`, "an associated-type binding `Item := &T` / `&mut T` is a reference type, not a
local borrow" (`Item := &A`, `Item := &i64`, `Item := (&i64)`, `Item := &mut i64`, and a block's `y := &xs`).

`std/prelude.yo` keeps `_RefTo(A)` until `SEED_VERSION` carries this fix: the seed evaluates the tree's prelude when it
builds stage 1, and a seed without the fix rejects `Item := &A` there.
