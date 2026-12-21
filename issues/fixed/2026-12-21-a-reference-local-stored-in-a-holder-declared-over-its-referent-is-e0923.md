# A reference local stored in a holder whose type spells its referent's origin is E0923

**Severity:** S2 — a valid program is rejected: `h = .Some(r)` with `r := &x` and `h` declared
`Option(&(i32, x))` reports that `h`'s origin does not name `r`. The workaround is to leave the holder's origin
unspelled (`Option(&i32).None`), which the flow inference accepts and tracks correctly.

- Filed: 2026-12-21, by lane `v91-arena-std`: a chain of `std/heap/bump.yo` arena nodes built in a loop
  cannot use the origin-parameterized node type of ZIG_STYLE_ALLOCATORS §4.1
  (`Node(p)` with `next : Option(&(Node(p), p))`): `last = .Some(&n.*)` and `last = .Some(n)` into
  `mut(last) := Option(&(Node(arena), arena)).None` are both E0923. `std/heap/bump.test.yo` builds its chain over a
  `Self`-linked node with an unspelled origin instead.
- Status: fixed 2026-12-21 by lane `v91-fix-k1-origins` (branch `v0291/fix-handle-origin`, with H1). Present on develop `425e1e8ea3`.

## Reproducer

```yo
f1 :: (fn() -> i32)({
  x := i32(1);
  mut(h) := Option(&(i32, x)).None;
  r := &x;
  h = .Some(r);
  match(h, .Some(v) => v.*, .None => i32(0))
});
export(f1);
```

```text
error[E0923]: Cannot assign a value holding origin `r` to `h`: its type is declared over `Option(&i32)`, whose origin does not name `r`, and a holder points only into the places its origin lists.
  --> e0923b.yo:5:7
  |
5 |   h = .Some(r);
  |       ^
help: declare the holder over `r` too (a union), or assign a value that does not hold it
help: run `yo explain E0923` for more information
```

With `mut(h) := Option(&i32).None;` the program is accepted, and a write to `x` while `h` is live is E0911,
so the flow-inferred holder resolves `r` to `x`.

## Root cause

`_bind_join_subset_check` (`src/evaluator/utils.yo`) named each root of the stored value by its binding: a
parameter by its slot's origin names, a capture-list borrow by its outer place, any other local by its own name.
A reference local `r := &x` is a root of `.Some(r)` (R-READ: its own place stands for its referent), so the
check compared `r` with the holder's spelled `x` and rejected it. The flow-inferred path grounds the root
through `r`'s entries (`_origin_ground_root`), which is why the unspelled holder was accepted.

It became reachable from `tests/arena-origin.test.yo`'s cycle walk with H1's fix
(`issues/fixed/2026-12-21-a-reference-read-out-through-a-reference-handle-does-not-keep-its-origin-borrowed.md`):
`at = n.next.get()` used to hold nothing; it now holds the reference local `a`, and the holder
`Option(&(_CycNode(arena), arena))` rejected it.

## Fix

`_subset_root_names_into` names a local reference binding's root by its referents
(`reference_binding_referents`: its entries, a payload's held set, a borrowed `match` binding's scrutinee),
each named the same way, recursively; a local with no referents is named itself, as before. A store through a
parameter of a reference local into a local still names the local (E0912).

## Test

- `tests/borrow-spelling.test.yo`: "a reference local fits a holder spelled over its referent" (the
  reproducer) and `bs_spelled_holder_of_a_reference_local_freezes` (a write to `x` while `h` is live is E0911).
- `tests/arena-origin.test.yo`'s cycle test, which walks the cycle through the spelled holder `at`.
