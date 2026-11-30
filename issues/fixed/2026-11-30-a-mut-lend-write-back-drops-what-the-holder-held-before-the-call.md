# A `&mut` lend's write-back drops what the holder held before the call

**Severity:** S1 — a safe program passes `yo check`, compiles, and reads freed memory (ASan: heap-use-after-free). No `unsafe`, no raw pointer.

- Filed: 2026-11-30, found by the census for `issues/fixed/2026-11-29-a-spelled-origin-holder-lent-mut-to-a-callee-that-stores-does-not-freeze-the-lent-place.md`.
- Status: fixed (2026-11-30, branch `v0282/s1-spelled-origin-holder`, with the 2026-11-29 fix).
- Seen on: the v0.2.81 seed (the tree's std).

## Reproducer

`issues/repros/2026-11-30-a-mut-lend-write-back-drops-what-the-holder-held-before-the-call.yo`:

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
put_b :: (fn(generic(p : Origin), dst : &mut Tuple(Option(&(i64, p)), Option(&(i64, p))), v : &(i64, p)) -> unit)({
  dst.1 = .Some(v);
});
main :: (fn() -> unit)({
  mut(xs) := ArrayList(i64).new();
  xs.push(i64(7));
  mut(ys) := ArrayList(i64).new();
  ys.push(i64(8));
  mut(c) := (Option(&i64).None, Option(&i64).None);
  c.0 = .Some(&xs(usize(0)));
  put_b(&mut c, &ys(usize(0)));
  mut(i) := i64(0);
  while(i < i64(4096), {
    xs.push(i);
    i = (i + i64(1));
  });
  println(`${match(c.0, .Some(r) => r.*, .None => i64(-1))}`);
});
export(main);
```

`c.0` holds `&xs(usize(0))`; `put_b` writes only `c.1`. The pushes reallocate `xs`, and the last line reads the old buffer.

Expected: E0911 at `xs.push(i)`, as without the `put_b` call:

```text
error[E0911]: Cannot write `xs` here: `c` borrows `xs(usize(0))` with `&` and is still live, and a `&` borrow freezes its place: while it is live, `xs(usize(0))`, the places inside it and the places containing it are not written or moved.
```

## Output

`yo check` (v0.2.81): `evaluator OK`. Compiled with `--optimize 1 --sanitize address --allocator system` and run:

```text
==138854==ERROR: AddressSanitizer: heap-use-after-free on address 0x6cebf89e1870 at pc 0x59ad43c6da10 bp 0x6cbbf63fec30 sp 0x6cbbf63fec28
```

The same hole with a callee that may not store at all (`set(&mut r, &c, false)` after `set(&mut r, &bs(usize(0)), true)`,
`set` storing only when its `bool` is true): `r` still points into `bs`, and growing `bs` was accepted.

## Root cause

`lend_through` step 3 (`src/evaluator/calls/function.yo`) wrote the solved roots back into a `&mut`-lent holder with
KILL + GEN (`bind_join_roots_for(..., kill : true)`) when the holder was the single end of its re-borrow chain and
not a field path: it assumed the callee's store replaced the holder's value. A callee may store conditionally, or
into one of several members, and then the holder still holds what it held. KILL removed the field write's join
entry `xs(usize(0))`, so the write of `xs` saw no live loan.

## Fix

The write-back only GENs (`_lend_write_back_into` passes `kill : false`; its `kill` parameter and
`ReborrowLink.is_end`, which only fed it, are gone). Rust agrees: a call through `&mut` never shortens the regions
the caller's holder carries, and only a direct assignment kills.

## Test

G-B rows `tests/origins/unsound/lend-write-back-partial-store` (the reproducer) and
`lend-write-back-conditional-repoint` (the conditional store), both E0911, and the positive twin
`lend-write-back-partial-store-pos`. The seed accepts both negatives.
