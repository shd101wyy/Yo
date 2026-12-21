# A binding more than 64 armed statements back loses its look-ahead, so a later join holds nothing

**Severity:** S1 — `yo check` accepts a write to a place while a reference re-pointed into it is still live, once more than 64 binding statements separate the reference's `mut(r) :=` from the re-point. The reproducer is a heap-use-after-free under ASan.

**Found:** 2026-12-21, by lane `v91-fix-k1-origins` while tracing H1 (`issues/fixed/2026-12-21-a-reference-read-out-through-a-reference-handle-does-not-keep-its-origin-borrowed.md`). Reproduces with K1's stage 1 (develop `e33331c36f`'s code) and with the v0.2.90 seed.

## Reproducer

`issues/repros/2026-12-21-a-binding-more-than-64-armed-statements-back-loses-its-look-ahead.yo`, in short:

```yo ignore
mut(xs) := ArrayList(i32).new();
xs.push(i32(7));
mut(ys) := ArrayList(i32).new();
ys.push(i32(8));
mut(r) := xs.index(usize(0));
_d1 := i32(1);
// … 70 binding statements …
r = ys.index(usize(0));
mut(i) := usize(0);
while(i < usize(1000), {
  ys.push(i32(1));
  i = (i + usize(1));
});
println(r);
```

`yo check` exits 0. With three `_dN` statements instead of 70 it is rejected, as it should be:

```text
error[E0911]: Cannot write `ys` here: `r` borrows `ys` with `&` and is still live, …
```

Compiled with `--sanitize address` and run:

```text
==1231410==ERROR: AddressSanitizer: heap-use-after-free on address 0x7c1ff63e0030 at pc 0x5555556cd0c9 bp 0x7bfff3ffecb0 sp 0x7bfff3ffeca8
READ of size 4 at 0x7c1ff63e0030 thread T1
```

## Root cause

`local_borrow_set_lookahead` (`src/evaluator/utils.yo`) pushes one `_LbLookahead` frame per armed binding statement (a lend, a call or atom right-hand side, a `mut(...)` binding, a typed declaration) onto `g_lb_lookaheads`, and evicts the OLDEST frame once 64 are pending. Frames are never removed when their block ends. A later `=` join on a mutable binding finds the binding's statement through `_lb_binding_site_of`, which scans those frames. When the frame is gone, `bind_join_roots_for` falls back to `LocalBorrowRange(last_use : <binding token>, end : <join token>)`: the joined entry is dead at once, and nothing holds `ys`.

The same lookup serves `lb_holder_moved` and `_lb_join_root_end`, and `local_borrow_range_of` for a binding evaluated after more than 64 nested armings (a long block inside its right-hand side).

## Fix direction

Scope the frames to their block instead of a global FIFO: pop a block's frames when the block ends (`local_borrows_mark`/`local_borrows_truncate` already bracket every block), and share one statement list per block so a frame is O(1), not a copy of the block. Then no cap is needed and no live block's frame is ever evicted.

## Test

The reproducer moves to `tests/origins/unsound/` with `// expect: E0911` with the fix.
