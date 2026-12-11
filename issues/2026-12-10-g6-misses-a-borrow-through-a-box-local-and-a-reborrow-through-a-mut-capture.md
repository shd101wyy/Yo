# G6 misses a borrow through a `Box` local and a reborrow through a `&mut` capture

**Severity:** S2 — two `gen` bodies GENERATORS G6 rejects pass `yo check`; both run clean (the plan's findings c and d), so the gap is a rule the checker does not yet enforce, not a dangling reference.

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

Open. The regression tests are the two corpus rows, deferred in
`scripts/generators-corpus.sh` to this doc until they hold.
