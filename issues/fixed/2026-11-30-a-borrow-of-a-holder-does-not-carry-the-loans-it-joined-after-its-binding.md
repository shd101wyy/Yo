# A borrow of a holder does not carry the loans the holder joined after its binding

**Severity:** S1 — a safe program passes `yo check`, compiles, and reads freed memory (ASan: heap-use-after-free). No `unsafe`, no raw pointer.

- Filed: 2026-11-30, found by the census for `issues/fixed/2026-11-29-a-spelled-origin-holder-lent-mut-to-a-callee-that-stores-does-not-freeze-the-lent-place.md`. Not fixed there: the root cause is in how a root is grounded, not in the `&mut` lend's write-back.
- Status: fixed (2026-11-30, branch `v0282/s1-holder-borrow-grounding`).
- Seen on: the v0.2.81 seed and a tree binary with the 2026-11-29 fix (the tree's std), 2026-11-30.

## Reproducer

`issues/repros/2026-11-30-a-borrow-of-a-holder-does-not-carry-the-loans-it-joined-after-its-binding.yo`:

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
main :: (fn() -> unit)({
  mut(xs) := ArrayList(i64).new();
  xs.push(i64(7));
  mut(d) := Option(&i64).None;
  d = .Some(&xs(usize(0)));
  c := &d;
  mut(i) := i64(0);
  while(i < i64(4096), {
    xs.push(i);
    i = (i + i64(1));
  });
  println(`${match(c.*, .Some(r) => r.*, .None => i64(-1))}`);
});
export(main);
```

`d` holds `&xs(usize(0))` from the assignment, `c` borrows `d`, the pushes reallocate `xs`, and `c.*` reads the
old buffer. Expected: E0911 at `xs.push(i)` (`d`, reached through `c`, borrows `xs(usize(0))`).

## Output

`yo check`: `evaluator OK`. Compiled with `--optimize 1 --sanitize address --allocator system` and run:

```text
==342204==ERROR: AddressSanitizer: heap-use-after-free on address 0x7638cb9e1870 at pc 0x5efaaf67a718 bp 0x7608c93fec50 sp 0x7608c93fec48
```

## The shapes

| Shape | Result |
| --- | --- |
| The reproducer: `d = .Some(&xs(usize(0)))`, then `c := &d` | accepted; use after free |
| `copy_into(&mut c, &d)` (`dst : &mut Option(&(i64, p)), src : &Option(&(i64, p))`, `dst.* = src.*`) after `d = .Some(&xs(usize(0)))` | accepted; use after free |
| The same with spelled holders `Keep(xs)`, `d`'s loan from a field write `d.kept = .Some(&xs(usize(0)))` or a `&mut` lend `d.put(&xs(usize(0)))` | accepted |
| Control: `d`'s loan from its binding, `d := Option(&i64).Some(&xs(usize(0)))` (or `Keep(xs)(kept : .Some(&xs(usize(0))))`), then `copy_into(&mut c, &d)` | E0911, correct |

## Root cause (first pass)

A root reached through a holder is grounded by `_origin_ground_root` (`src/evaluator/utils.yo`), which reads the
holder's entries through `_holder_roots_named_into`. That walks `g_local_borrows`, the binding-site registrations
only. The join entries a later `=` store, field write or `&mut` lend write-back added to the holder's flow set are
kept apart (the join records), so a borrow of the holder, or a value copied out of it through a `&`, carries the
binding's loans and not the joined ones. Each join entry ends at the holder's own last use, which here comes before
the write.

## Test

G-B rows in `tests/origins/unsound/` (`scripts/origins-unsound.sh`):

- E0911 (each accepted before the fix): `holder-borrow-joined-loan` (the reproducer), `holder-borrow-joined-loan-chain`
  (`e := &c`, `c := &d`), `holder-copy-from-joined-holder` (the `copy_into` form) and
  `holder-copy-from-spelled-holder` (`d.put(&xs(usize(0)))`, then `c.copy_from(&d)` on `Keep(xs)` holders).
- Accepted, against over-rejection: `holder-borrow-joined-loan-pos` (the write after `c`'s last use),
  `holder-borrow-replaced-join-pos` (a join a later whole-holder assignment replaced is not reached),
  `holder-borrow-other-root-pos` (`d` holds another root) and `holder-mut-borrow-shared-read-pos` (a `&mut` borrow of
  `d` keeps `d`'s shared loan shared: reading `xs` while it is live passes).

## Fix

Two sites in `src/evaluator/utils.yo` read a holder's binding entries and not its flow set. The fix completes the
existing mechanism at each one; neither needed a new design.

- **A borrow of a holder** (`local_borrow_register`): a borrow already keeps its parents (the binding entries of the
  place it borrows, transitively) live as long as itself, decision 38 A's transitive freeze. Its flow-set twin
  `_lb_extend_holder_joins` now extends the join entries the same way: those of the borrowed holder, of each parent,
  and of each holder a parent borrows (so `e := &c` over `c := &d` reaches `d`'s). Only entries still holding at the
  borrow are extended: an entry a later whole-holder assignment ended (`_lb_join_root_end`) is not. The entries keep
  their own mode and their own holder, so the error names `d` (`d` borrows `xs(usize(0))`), as it does for a loan from
  `d`'s binding.
- **A join grounded through a holder** (`_origin_ground_root`, reached from `bind_join_roots_for`, `lend_through`'s
  write-back and the capture stores): a root's entries are now its binding's plus its live join entries at the join
  (`_holder_live_join_roots_into`). `bind_join_roots_for` grounds before it KILLs, so a root at the holder itself reads
  what the holder held before the assignment.

Re-grounding the borrow (copying `d`'s joined places into `c`'s own record) was the alternative for the first site.
It would freeze those places in `c`'s mode, so `c := &mut d` would lock a shared loan of `d` exclusively. It would
also break the symmetry with the binding-entry case, which extends and does not copy.
