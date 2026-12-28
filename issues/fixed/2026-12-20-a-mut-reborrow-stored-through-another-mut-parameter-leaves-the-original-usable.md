# A `&mut` reborrow stored through another `&mut` parameter leaves the original parameter usable

**Severity:** S1 — `yo check` accepts a function that stores `&mut b.*` into the caller's storage behind another `&mut` parameter and then keeps using `b`; the two exclusive paths alias, and the reproducer is a heap-use-after-free under ASan.

**Found:** 2026-12-20, by lane `v91-k1` (K1's row N6, `tests/origins/unsound/k1-cell-mut-cycle.yo`, was accepted once RN let its recursive `Node(p)` type-check; the plain-field twin below is accepted too, so the hole is not the cell's). Reproduces on develop (`11b1ebca35`, the loop-clauses stage 1) and on K1's stage 1 (`4b2bab4999`).

## Reproducer

`tests/origins/unsound/param-store-mut-reborrow-stored-through-mut-param.yo` (first parked as a repro):

```yo
{ ArrayList } :: import("std/collections/array-list");
{ println } :: import("std/fmt");
_evil :: (fn(generic(p : Origin, q : Origin), a : &mut(Option(&mut(ArrayList(i32), p)), q), b : &mut(ArrayList(i32), p)) -> i32)({
  a.* = Option(&mut(ArrayList(i32), p)).Some(&mut b.*);
  r := b.index(usize(0));
  match(
    a,
    .Some(m) => {
      mut(i) := usize(0);
      while(i < usize(1000), {
        m.push(i32(7));
        i = (i + usize(1));
      });
    },
    .None => ()
  );
  r.*
});
main :: (fn() -> unit)({
  mut(xs) := ArrayList(i32).new();
  xs.push(i32(7));
  mut(slot) := Option(&mut ArrayList(i32)).None;
  n := _evil(&mut slot, &mut xs);
  println(&n);
});
export(main);
```

`yo check` exits 0. `yo compile <file> --sanitize address` then running the binary:

```text
==3058868==ERROR: AddressSanitizer: heap-use-after-free on address 0x7c1ff65e0010 at pc 0x5555556cd2d7 bp 0x7bfff3ffec10 sp 0x7bfff3ffec08
READ of size 4 at 0x7c1ff65e0010 thread T1
```

`r` borrows the list's buffer through `b`; the pushes through the stored alias `m` reallocate it; `r.*` reads the freed buffer.

The minimal form (no ASan needed to see the acceptance):

```yo
_link :: (fn(generic(p : Origin, q : Origin), a : &mut(Option(&mut(i32, p)), q), b : &mut(i32, p)) -> unit)({
  a.* = Option(&mut(i32, p)).Some(&mut b.*);
  b.* = i32(3);
  _ := a.*.is_some();
});
```

is accepted, while the same store into a LOCAL holder is rejected as it should be:

```yo ignore
_link :: (fn(generic(p : Origin), b : &mut(i32, p)) -> unit)({
  mut(o) := Option(&mut i32).None;
  o = .Some(&mut b.*);
  b.* = i32(3); // error[E0911]: Cannot write `b` here: `o` borrows `b` with `&mut` and is still live
  _ := o.is_some();
});
```

## Root cause

Traced by behaviour, not yet in the code: the store `a.* = v` through a `&mut` parameter checks `v`'s origins against the pointee's declared origin (`p` here, so `&mut b.*` passes the E0923 rule), but records the lend of `b`'s place on no holder the body tracks. A local holder (`o`) gets the loan and keeps `b` exclusive while it is live; the referent of a parameter is the caller's storage, and nothing in the callee holds the loan, so `b` stays usable for the rest of the body although the stored `&mut` (origin `p`) outlives the call. The fix is the reborrow rule for a store into storage of a spelled origin: a `&mut` reborrow of `b` stored where origin `p` names it keeps `b` exclusive to the end of the body (Rust's "reborrowed for `'p`"); a `&` reborrow keeps it frozen. The shared-reborrow variant (`a.* = .Some(&b.*)` followed by a write through `b`) was not probed.

## What K1 did

K1 walls a `&mut` under an `UnsafeCell` (E0909, `type_holds_mut_ref_under_unsafe_cell` in `src/types/utils.yo`), as its brief rules for an accepted N6: the cell form of this hole (`a.next.set(.Some(&mut b.*))` through `&self`) is closed by the wall, not by this fix. When this issue is fixed, the wall can go and N6 can expect E0911.

## Fix

Lane `v91-fix-k1-origins`, branch `v0291/fix-k1-origins` (H2). H1, which it builds on, is merged as #2603.

1. **The reborrow rule for a store into a parameter's storage** (`src/evaluator/utils.yo`, `bind_join_roots_for`). A join into a body parameter's storage (a holder with no binding site: `a.* = .Some(&mut b.*)`, `a.next = …`) keeps every ground root that is another body parameter (`_lb_root_is_body_parameter`) borrowed to the end of the body, in the stored reference's mode: a `&mut` reborrow keeps `b` exclusive, a `&` one keeps it frozen. The stored reference's origin outlives the call, so no later use in the body can end it. The body's end is pushed by `evaluate_begin` for each function body (`local_borrow_body_begin`/`local_borrow_body_end`, `g_lb_body_ends`, restored with `LocalBorrowMark.body_ends`). A value that is a read through a reference parameter (`a.* = b.*`, a deref site of `b`) copies the reference `*b` holds and reborrows nothing, so it is exempt: the swap `t := a.*; a.* = b.*; b.* = t` stays accepted.
2. **K1's wall goes** (`src/types/utils.yo`): `type_holds_mut_ref_under_unsafe_cell` and its helpers are deleted, and `origin_beyond_n2b` no longer walls a `&mut` under an `UnsafeCell`. The cell form of this hole (`a.next.set(.Some(&mut b.*))` through `&self`) is a store through the cell's `&` path, so the same rule closes it, and N6 (`tests/origins/unsound/k1-cell-mut-cycle.yo`) expects E0911.

The shared-reborrow variant was probed: `a.* = .Some(&b.*)` followed by a write through `b` was accepted too (a `&mut` written while a `&` stored for `p` reads it). The rule's `&` mode covers it.

## Test

- `tests/origins/unsound/param-store-mut-reborrow-stored-through-mut-param.yo` (the reproducer, E0911) and `param-store-shared-reborrow-stored-through-mut-param.yo` (E0911), each with a `-pos` control that reads `b` only before the store; both controls run clean under ASan.
- `tests/origins/unsound/k1-cell-mut-cycle.yo` (N6): E0911, formerly E0909.
- `tests/unsafe-cell.test.yo`: the wall row becomes "a cell over a `&mut` holds an exclusive borrow" and `uc_mut_reborrow_stored_through_a_cell_param` (E0911).
- `tests/origins/unsound/c1-arraylist-mut-cell-holds-exclusive.yo` (E0911, with a `-pos` control) replaces C1's row for the wall, `c1-arraylist-mut-cell-stays-walled` (E0909).
- `tests/internal/types-utils.test.yo`: `UnsafeCell(&mut i32)` carries its origin and is not walled.

## Related

A reference of an unrelated origin read out of a parameter's referent (`a.* = &b.*.*`) is a different hole, still open: `issues/fixed/2026-12-22-a-reference-read-out-of-a-parameters-referent-is-stored-under-another-origin.md`.
