# A stored reborrow of an arena handle does not freeze the handle: `&` is written through

**Severity:** S1 — memory safety: a `&Tok` stored from a cell-lent handle (`last = .Some(&a.*)`) stays
readable while safe code writes the same `Tok` through the handle (`a.val = …`), so a `&` reference observes
a write, which every rule built on `&` (no `&mut` alias, `Sync` reads) assumes cannot happen.

- Filed: 2026-12-21, by lane `v91-fix-l-origin` (the ruling `FABLE-L-ORIGIN-HOLE-RULING-2026-12-21`, §8: hole
  2, filed on its own). Found by lane `v91-arena-std` as the second shape of
  `issues/2026-12-21-an-arena-alloc-drops-the-origins-its-by-value-argument-carries.md`.
- Status: open, on develop since ZIG_STYLE_ALLOCATORS.A4-lend (#2582, `425e1e8ea3`; still on `5332db3a3a`); not in a release. Its
  plain-reference twin (`a := &mut x`) is older and is its own issue:
  `issues/2026-12-21-a-stored-reborrow-through-a-mut-reference-binding-does-not-freeze-the-binding.md`.

## Reproducer

`issues/repros/2026-12-21-a-stored-reborrow-of-an-arena-handle-does-not-freeze-the-handle.yo`:

```yo ignore
a := store.put(Tok(val : i64(1), prev : .None));
mut(last) := Option(&Tok).None;
last = .Some(&a.*);
a.val = i64(99);   // a write through `a` while `last`'s `&Tok` is live
match(last, .Some(r) => println(&r.val), .None => ());
```

`yo check` accepts it and the program prints `99`. The same holds for the `&mut a.*` form (two live `&mut`
to one `Tok`), for a link stored in a second handle (`b := store.put(Tok(val : i64(2), prev : .Some(&a.*)))`,
then `a.val = i64(99)` between two reads of `b.prev`'s `r.val`: it prints `1` then `99`), for a handle
declared before a loop whose body writes it at the top and stores `&a.*` at the bottom, and for
`a := store.put(String.from("x")); b := store.put(H(r : a.as_str())); a.push_str(…)` (a use-after-free once
`push_str` reallocates).

A capture `{ y : &a.* }` is rejected already (E0911: the capture keeps a borrow of `a` itself).

## Root cause

A `=` join grounds a root reached through a reference binding to that binding's own entries
(`_origin_ground_root`, `src/evaluator/utils.yo`): `last`'s flow set holds `a`'s entry, the place `store`
(shared, the cell lend). That is sound when a write through `a` conflicts at the ground place, which an
exclusive loan guarantees and the cell lend's `shared_loan` does not: the write through `a` is an access of
the place `a` by name (`local_borrow_place_of` stops at `.*`), and no live entry names `a`. Keeping `a` in
the join instead trips the scope check when `a` is a loop body's local (the loop-built chain).

## Decided fix

The ruling's rule P: a cell-lent `&mut` handle whose entries are read in place of the handle (a join, a
capture reborrow) is pinned, from that token to the handle's scope end, in the stored reborrow's mode. Rows in
`tests/unsafe-cell.test.yo`.
