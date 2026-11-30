# A borrow of a holder does not carry the loans the holder joined after its binding

**Severity:** S1 — a safe program passes `yo check`, compiles, and reads freed memory (ASan: heap-use-after-free). No `unsafe`, no raw pointer.

- Filed: 2026-11-30, found by the census for `issues/fixed/2026-11-29-a-spelled-origin-holder-lent-mut-to-a-callee-that-stores-does-not-freeze-the-lent-place.md`. Not fixed there: the root cause is in how a root is grounded, not in the `&mut` lend's write-back.
- Status: open.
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

To land with the fix: the reproducer and the `copy_into` form as G-B rows in `tests/origins/unsound/` (E0911), the
binding-site form as the positive control.
