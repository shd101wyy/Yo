# A binding more than 64 armed statements back loses its look-ahead, so a later join holds nothing

**Severity:** S1 — `yo check` accepts a write to a place while a reference re-pointed into it is still live, once more than 64 binding statements separate the reference's `mut(r) :=` from the re-point. The reproducer is a heap-use-after-free under ASan.

**Found:** 2026-12-21, by lane `v91-fix-k1-origins` while tracing H1 (`issues/fixed/2026-12-21-a-reference-read-out-through-a-reference-handle-does-not-keep-its-origin-borrowed.md`). Reproduces with K1's stage 1 (develop `e33331c36f`'s code) and with the v0.2.90 seed.

## Reproducer

`tests/origins/unsound/far-binding-repoint.yo` (filed as `issues/repros/…`), in short:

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

## Fix

The list is gone. `evaluate_begin_expression` pushes the block it evaluates onto `g_lb_blocks` (`local_borrow_block_begin`) and pops it when the statements end, on the error path too (`local_borrow_block_end`, by the depth in `LocalBorrowMark`): a definition-time trial swallows an error and the enclosing blocks go on. An entry is the block's own AST node, so it shares the statement list and costs O(1), and a statement needs no frame of its own.

- `local_borrow_range_of` finds the binding's statement by id in the innermost block that holds it (`_lb_block_stmt_of`).
- `_lb_binding_site_of` searches the same blocks by the binding's declaring token and returns the block's statements with the binding's index, which `lb_holder_moved` and `_lb_join_root_end` walk instead of looking the frame up a second time.

A lookup can only be for a binding in scope, whose block is by definition still on the stack: there is no bound to overflow, and a block that ended is never read. The four predicates that decided which statements to arm (`local_borrow_is_binding_stmt` and its kin) went with the list. One of them was a second hole: `issues/fixed/2026-12-22-a-binding-of-an-operators-result-has-no-live-range.md`.

The eviction also failed in the other direction: a holder with a `Drop` moved out more than 64 statements after its binding stayed live to its scope's end, a false E0911 (`far-drop-holder-moved-pos`).

Two holes of other causes that this lane's sweep found have their own issues: `issues/fixed/2026-12-22-a-mutable-pattern-binding-has-no-live-range-so-a-join-into-it-holds-nothing.md` and `issues/fixed/2026-12-22-the-origin-walks-stop-at-a-fixed-depth-and-drop-the-loans-below-it.md`.

## Verification

Rows: `tests/origins/unsound/far-*.yo`, 29 programs (63, 64, 65 and 70 statements; nested blocks; a loop and its back edge; closure, `io.async`, `gen` and generic bodies; an early exit; the statements inside the binding's own value; a root in an inner block; a `Drop` holder's move), and in `tests/local-borrows.test.yo` a rejection and a test for an error caught in a nested block.

- Before (develop `9b0d753442`'s checker): 13 of the 16 negatives are accepted (`far-binding-repoint-63`, `far-binding-loop-back-edge` and `far-drop-holder-maybe-moved` were rejected already), and `far-drop-holder-moved-pos` is a false E0911. The filed reproducer is a heap-use-after-free under ASan.
- After (stage 1 of `a38197ec4c`): all 29 match, and the positive twins run clean under ASan. `check ./std` and `check ./src` with `--require-solver` rc=0 (no new E0911 in the tree); 35 borrow, origin, async and std test files rc=0; `origins-unsound.sh` 4 shards, 888 passed, 0 failed; `origins-corpus.sh today` and `generators-corpus.sh today` rc=0.
