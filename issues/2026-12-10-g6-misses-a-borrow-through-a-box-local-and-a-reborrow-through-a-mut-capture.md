# G6 misses a borrow through a `Box` local and a reborrow through a `&mut` capture

**Severity:** S2 — two `gen` bodies GENERATORS G6 rejects pass `yo check`; both run clean (the plan's findings c and d), so the gap is a rule the checker does not yet enforce, not a dangling reference.

**2026-12-31, yo-b1d:** half repaired. `tests/generators/corpus/gen-box-source-borrowed.yo` is now E0942; `yo check` still accepts `gen-walk-mut-capture-twice.yo`.

## Symptom

Both rows of `tests/generators/corpus/` expect `LIVE_ACROSS_YIELD` (E0942)
and get no error from the G-1b stage 1:

```yo ignore
// gen-box-source-borrowed: the `split` iterator borrows `src.*`, a frame
// local's payload, across the `yield`.
words :: (fn(text : String) -> Impl(Iterator(Item := String)))(
  gen({ text }() => {
    src := Box.new(text);
    for(src.*.split(" "), w => {
      yield(w);
    });
  })
);
// gen-walk-mut-capture-twice: each loop reborrows the `&mut` capture.
twice :: (fn(xs : &mut ArrayList(i32)) -> Impl(Iterator(Item := i32)))(
  gen({ xs }() => {
    for(&mut xs.*, x => {
      yield(x.*);
    });
    for(&mut xs.*, x => {
      yield(x.*);
    });
  })
);
```

## Root cause

G6 (`_check_live_across`, `src/evaluator/builtins/gen.yo`) reads the
borrows `local_borrows_live_at` reports at the `yield` and asks whether one
freezes a place of the frame (`_is_frame_place`):

- The `for` over `src.*.split(" ")` binds its hidden iterator, an
  origin-carrying value, without a tracked borrow live across the `yield`,
  so no borrow reaches the check.
- A place reached through a reference binding is judged outside the frame,
  which is right for a `&` capture (`flatten` copies it) but not for a
  reborrow through a `&mut` capture, which freezes the capture itself.
  `local_borrow_place_of` stops at the deref, so `&mut xs.*` and a moved `xs`
  give the same place; telling them apart needs the binding's move state at
  the `yield`.

## Fix

**The `Box`-local half holds since #2588 (2026-12-21).** STD_RUST_ALIGNMENT P-3 made `split` a lazy iterator of
`&str` views. The `for`'s hidden iterator is now an origin-carrying view of `src.*`, and its borrow is tracked
live across the `yield`, so G6 reports E0942. The row's program yields `w.to_owned()`: a `&str` view has no
`to_string` unless `Display` is in scope, and the row tests G6, not that. The row is no longer deferred:
`tests/generators/corpus.tsv` records `E0942` today. Root cause 1 above (an untracked hidden iterator) is gone for
`split`. It still applies to an iterator that carries no origin, which no corpus row exercises.

**The `&mut`-capture half is open.** Its regression test is `gen-walk-mut-capture-twice`, deferred in
`scripts/generators-corpus.sh` to this doc until it holds.
