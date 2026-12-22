# A cell store through an arena handle makes the arena hold itself

**Severity:** S2 — a valid arena program is rejected with E0911. After two nodes are linked through their `Cell` (`a.link.set(.Some(b))`, `a : &(Node(arena), arena)`), every later exclusive access of the arena is rejected, even after the last use of every handle. The arena's `reset` is that access, which is the cycle gate's row P5 (`plans/backlog/REFERENCES_AND_ORIGINS.md` K1, `tests/origins/unsound/k1-cycle-reset-pos.yo`).

**Found:** 2026-12-20, by lane `v91-k1` (K1's cycle gate), on K1's stage 1 (`53a47ebac1`). K1 introduced it: before K1, a cell's payload could not hold a reference, so no such store existed.

## Reproducer

`tests/origins/unsound/k1-cycle-reset-pos.yo` (a two-slot raw-storage `Bump`, nodes linked through `Cell(Option(&(Node(arena), arena)))`). The essential lines:

```yo ignore
mut(arena) := Bump.new();
a := arena.alloc(Node(arena)(v : i32(1), link : Cell(Option(&(Node(arena), arena))).new(.None)));
b := arena.alloc(Node(arena)(v : i32(2), link : Cell(Option(&(Node(arena), arena))).new(.Some(a))));
a.link.set(.Some(b));
nb := a.link.get().unwrap();
assert(nb.v == i32(2), "a links to b");
arena.reset();
```

```text
error[E0911]: Cannot write `arena` here: `arena` borrows `arena` with `&` and is still live, and a `&` borrow freezes its place: while it is live, `arena`, the places inside it and the places containing it are not written or moved.
   --> tmp/k1r2.yo:36:3
   |
36 |   arena.reset();
   |   ^^^^^
note: `arena` borrows `arena` here:
   --> tmp/k1r2.yo:28:7
   |
28 |   mut(arena) := Bump.new();
   |       ^^^^^
note: its last use is in the same statement as the access, here:
```

Rust accepts the equivalent (`&'a Node<'a>` handles from a `&'a Arena`). The arena's type does not mention `'a`, so the arena's later uses do not extend the borrow.

## Root cause

K1 extended `lend_through`'s flow write-back to `&` lends of cell holders (`flow_write_back_through(..., shared_cell : true)`, `src/evaluator/utils.yo`). In `a.link.set(.Some(b))` the holder is `a`, a local shared borrow whose root is `arena`. The solved set, `b`'s roots (`arena`, shared), was joined into `arena`. So `arena` held a borrow of `arena`, live at every use of `arena`, and the arena's own `reset` conflicted with it. The other write-back path (`_lend_write_back_into` over the reborrow chain) already skips a holder whose type carries no origin. The shared-cell branch had no such test. A type that carries no origin cannot hold the stored reference: the arena's slots are raw storage, and since R0 a raw pointer carries no origin.

## Fix

In `flow_write_back_through`, a shared target joins only when its root variable's type carries an origin (its value type, or the slot type of a reference binding), the same test the chain path makes. A `&mut` target joins as before. Tests:

- `tests/origins/unsound/k1-cycle-reset-pos.yo` resets the arena after the cycle's last read and then allocates from it again (accepted, and runs clean under ASan).
- The guard `reset` while `nb` is still read afterwards was meant to stay E0911. It is accepted, and was masked by the self-hold until this fix: `nb` comes out of a cell through the handle `a`, and such a read does not keep `arena` borrowed. That is a separate, older hole (it reproduces with a plain field on develop): `issues/fixed/2026-12-21-a-reference-read-out-through-a-reference-handle-does-not-keep-its-origin-borrowed.md`, whose reproducer is the guard row.
