# A holder copied at a loop's head misses the loan its source takes on the back edge: a use-after-free

**Severity:** S1 — memory safety: safe code reads freed memory. A copy of a holder at the top of a loop body
(`n := last;`) holds, from the second iteration on, the loan the bottom of the body joined into `last`; a
write of that loan's place between the copy and a read of `n` is accepted.

- Filed: 2026-12-21, by lane `v91-fix-l-origin` (the ruling `FABLE-L-ORIGIN-HOLE-RULING-2026-12-21` §5 probe
  5: "not L's; file it if it reproduces").
- Status: fixed on branch `v0291/fix-l-open` (lane `v91-fix-l-open`). Present on develop `425e1e8ea3` and
  `5332db3a3a` and in the published v0.2.89 and v0.2.90; independent of the arena lend.

## Reproducer

`issues/repros/2026-12-21-a-holder-copied-at-a-loop-head-misses-the-loan-its-source-takes-on-the-back-edge.yo`:

```yo ignore
while(i < i64(40), {
  n := last;                           // iteration 2 on: `n` holds `s`
  s.push_str("0123456789abcdef");      // reallocates `s` while `n` is live
  match(n, .Some(r) => println(r), .None => ());
  last = .Some(s.as_str());
  i = (i + i64(1));
});
```

`yo check` accepts it. Compiled with `--sanitize address`:

```text
==3374748==ERROR: AddressSanitizer: heap-use-after-free on address 0x7c3ff63e0010 at pc 0x5555556774a5 bp 0x7bfff3ffe940 sp 0x7bfff3ffe100
READ of size 37 at 0x7c3ff63e0010 thread T1
```

## Root cause

`n`'s `bind` reads `last`'s flow set at `n := last;`, where, on the first evaluation of the body, `last` holds
nothing (its `.None` initializer). The back-edge check (A19b, `local_borrow_loop_end`) re-judges the body's
accesses against the join entries the bottom's `last = .Some(s.as_str())` makes, but `n`'s own binding never
receives them: the copy is a second holder whose set is computed once, on the forward path. A copy of a holder
inside a loop needs its source's set at the back edge too (the reaching definitions of `last` at the head are
the initializer's and the bottom's).

The same hole holds for every way a holder takes what `last` holds before the store, all probed and accepted
on `bin-f1`: a lend `r := &last`, a join `m = last` into a holder declared before the loop, a field write
`w.o = last`, a wrapping literal `W(o : last)`, a copy of the copy (`k := n`), a call whose result holds its
receiver's origin (`last.unwrap_or("x")`) and a closure capturing `last` by value (`{ last }() => …`). A
`match` on `last` and a join made after the write were already E0911 (A19b sees `last` mentioned there).

## Fix

`local_borrow_loop_end` judges a third thing the back edge carries (`_lb_loop_check_copies`,
`src/evaluator/utils.yo`). While a runtime loop evaluates, two logs record:

- every holder an origin computation reads (`_holder_roots_into` → `_lb_loop_note_read`: the holder, its
  declaration, the read's token);
- every sink: `bind` (`n := v`), `bind_join` (`m = v`), `place_write_join` (`w.o = v`), a `&mut`
  argument's write-back (`_lend_write_back_into`), a borrow registration (`local_borrow_register`, a lend
  `r := &h` rooted at `h`) and a re-point (`lb_loop_note_repoint`), each with the holder, the value (or the
  borrowed place's root) and the holder's live-range end.

At the loop's end, a sink whose value spans a read of `h` (or whose place is rooted at `h`) is a copy of `h`.
For each entry the loop GEN'd into a holder `h` declared before the loop, every copy of `h` made earlier in
the text than the store holds that entry from the second iteration on, and so does, transitively, a copy of
such a copy made after it (or anywhere, for a copy declared before the loop). Each access the loop recorded
that conflicts with the entry's places is E0911 where the copy is live: a body local from the copy to the end
of its live range, a holder declared before the loop by `_lb_live_via_back_edge`. The message names the copy,
the holder it took from, and the store the back edge carries:

```text
error[E0911]: Cannot write `s` here: `n` took what `last` held, which from the loop's second iteration on includes the `&` borrow of `s` the body stores into `last`; `n` is still live, and a `&` borrow freezes its place: …
```

The logs are truncated with the loop's accesses (at the outermost loop's end, and by `local_borrow_flow_restore`
through `LocalBorrowMark`). A loop GENs no entry into an outer holder in most code, and the check returns at
once then.

## Verification

Rows: eight G-B programs `tests/origins/unsound/loop-head-copy-*.yo` (binding, lend, outer join, field write,
wrapped, chain, `unwrap_or`, closure capture), three positive twins, and four `comptime_expect_error` rows and one
test in `tests/local-borrows.test.yo`.

- Before (`bin-f1`, L's 0440ccd4d1): every negative is accepted and fails under ASan with a heap-use-after-free;
  the twins run clean; `tests/local-borrows.test.yo` fails to compile at the first new row.
- After (stage 1 `bin-h4c`, built from `af00e6d33a`, the branch rebased on develop `e8945b56ac`; the head
  `5647e0bdd4` on develop `33d37c0599` has the same `src/` and `std/`): 8/8 negatives E0911, 3/3 twins RUN-OK.
  `check ./src` and `check ./std --require-solver` rc=0; 21 borrow and origin language files rc=0, with
  `tests/local-borrows.test.yo` 39 passed and `tests/unsafe-cell.test.yo` 29 passed (re-run after develop's
  #2594); `origins-unsound.sh` 4 shards, 828 passed, 0 failed; `origins-corpus.sh today` 152 passed, 0 failed;
  seven `tests/internal` files rc=0.
