# After a consumed lazy iterator, a view of its source keeps the source frozen against a later `&self` call (E0911)

**Severity:** S3 — a read-only `&self` method call on a `String` is rejected with E0911 because an earlier,
already-consumed lazy iterator's borrow still counts: the shape only compiles when the `&self` call is
reordered before the view binding or the iterator's items are owned (`collect`) instead of consumed in place.

- Filed: 2026-12-20, lane `v91-strings` (found by `scripts/check-docs.py` on the P-3 doc examples; not a
  blocker for the views themselves — the same calls with no consumed iterator in front pass).
- Status: fixed in v0.2.100.

## Reproducer

`tmp/fixme.yo`:

```yo
{ String } :: import("std/string");
main :: (fn() -> unit)({
  s := String.from("  one , two  ");
  n := s.split_whitespace().count();
  t := s.trim();
  first := s.chars().next();
  _ := (n, t == "one", first, s.len());
});
export(main);
```

```text
error[E0911]: Cannot write `(s.chars)()` here: `t` borrows `s` with `&` and is still live, and a `&` borrow freezes its place: while it is live, `s`, the places inside it and the places containing it are not written or moved.
help: run `yo explain E0911` for more information
```

Each piece in isolation is fine, and reordering passes:

- `n := s.split_whitespace().count();` then `t := s.trim();` with no later `s.chars()` — passes.
- the same program with `first := s.chars().next();` bound BEFORE `t := s.trim();` — passes.
- `owned := s.split_whitespace().map(w => w.to_owned()).collect(ArrayList(String));` (the items owned, not
  consumed through the iterator) then `t := s.trim();` then `s.chars()` — passes.
- `t := s.trim();` then `s.len(); s.trim_start(); s.chars(); t.len();` with NO consumed iterator in front —
  passes.

So the trigger is the consumed `count()` iteration (whose `&mut` receiver borrows the `StringSplitWhitespace`
iterator, which holds `&s`) extending a freeze over `s` past the view binding, and the next `&self` call on
`s` — `s.chars()`, whose `StringChars` construction holds a new borrow of `s` — being scored as the write the
freeze rejects, while the projection calls (`s.trim()`, `s.len()`) at the same point are not.

## Root cause

The loan's last-use range for a consumed-by-value-trait-method iterator (`count()` takes the iterator through
its `&mut Self` receiver) is not closed at the call: the borrow the `StringSplitWhitespace` holds on `s`
stays live for the enclosing block, so the place is treated as frozen when the later `s.chars()` constructs
its own borrow-holding iterator. The message names the wrong borrower (`t`, the trim view) because the two
shared borrows of `s` are joined and the diagnostic picks the still-live view. This is a
borrow-checker-completeness miss in the same family as BORROW_CHECKER_COMPLETENESS §7 / P4-0's last-use
ranges (a bound closure's capture borrows are ordinary loans with a last-use range), not a P-3 view rule: no
view rule should turn a `&self` read into a write.

## Fix direction

Close the iterator's source borrow at its last use (the `count()` call), as the P4-0 last-use ranges do for
capture borrows; and audit why a `&self` construction-holding call (`s.chars()`) is scored as a write under a
live shared borrow at all — a projection call at the same point is not.

## Fix

Fixed in v0.2.100. The refusal was the tree borrow checker's, which is deleted; the loan-facts pass accepts the program, and it runs clean under the address sanitizer.

Test: `tests/origins/accepted/a-consumed-iterators-borrow-keeps-the-source-frozen-against-a-later-self-call.yo` (`scripts/origins-unsound.sh`).
