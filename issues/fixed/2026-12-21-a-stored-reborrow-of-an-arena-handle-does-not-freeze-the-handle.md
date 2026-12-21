# A stored reborrow of an arena handle does not freeze the handle: `&` is written through

**Severity:** S1 — memory safety: a `&Tok` stored from a cell-lent handle (`last = .Some(&a.*)`) stays
readable while safe code writes the same `Tok` through the handle (`a.val = …`), so a `&` reference observes
a write, which every rule built on `&` (no `&mut` alias, `Sync` reads) assumes cannot happen.

- Filed: 2026-12-21, by lane `v91-fix-l-origin` (the ruling `FABLE-L-ORIGIN-HOLE-RULING-2026-12-21`, §8: hole
  2, filed on its own). Found by lane `v91-arena-std` as the second shape of
  `issues/fixed/2026-12-21-an-arena-alloc-drops-the-origins-its-by-value-argument-carries.md`.
- Status: fixed on branch `fix/l-origin-holes` (v0.2.91), before L shipped in a release. Its plain-reference
  twin (`a := &mut x`) was older and is fixed by the same rule:
  `issues/fixed/2026-12-21-a-stored-reborrow-through-a-mut-reference-binding-does-not-freeze-the-binding.md`.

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

## Fix

Rule P of `plans/backlog/ZIG_STYLE_ALLOCATORS.md` §4.3: `_origin_ground_root` (`src/evaluator/utils.yo`), where a
join reads a `&mut` reference binding's entries in place of the binding, calls `_pin_reference_handle`. The pin
is a `LocalBorrowInfo` with `handle_pin` set, in `g_local_borrow_joins` under a hidden `<pin>` name that no
holder lookup matches, whose one place is the binding, in the stored reborrow's mode, from the store to the
binding's scope end. A19b judges it as live around the back edge when the binding is declared before the loop;
the yield check skips it; the E0911 names the store.

## Verification

`tests/unsafe-cell.test.yo`: `uc_p_stored_shared_reborrow`, `uc_p_stored_mut_reborrow`,
`uc_p_link_in_a_second_handle` and `uc_p_handle_before_a_loop` are accepted by develop `5332db3a3a` and rejected
after; `uc_p_capture_reborrow` was rejected before and after; the test "P: a chain of handles linked in a loop
walks back" (each node written, then linked) passes before and after.
