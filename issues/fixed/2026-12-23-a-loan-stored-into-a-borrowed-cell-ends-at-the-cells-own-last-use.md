# A loan stored into a borrowed cell ends at the cell's own last use

**Severity:** S1 — a use after free in safe code that `yo check` accepts.

**Status:** Fixed in v0.2.96: the loan-facts pass decides (`plans/backlog/LOAN_FACTS_PASS.md` §8.5, item 2) and refuses it. Tests: `tests/origins/facts/review/cell-filled-while-it-is-borrowed.yo` (E0911).

**Found:** 2026-12-23, by lane `v93-capture-store-join`. It needs no closure and no loop.

## Reproducer

```yo ignore
mut(y) := L();                   // a heap string
mut(slot) := Option(&str).None;
cell := Cell(Option(&str)).new(.None);
{
  k := &cell;
  s := &mut slot;
  cell.set(.Some(y.as_str()));   // the last mention of `cell`
  s.* = k.get();
};
y = String.from("q");
match(slot, .Some(r) => println(`OUT: ${r}`), .None => ());
```

`yo check` returns 0 with a compiler built from develop on 2026-12-23, and under `--sanitize address` the program is a heap-use-after-free. It should be E0911 at `y = String.from("q")`. With `cell.set` before `k := &cell` it is E0911.

## Root cause

`bind_join_roots_for` (`src/evaluator/utils.yo`) gives the entry of a store the live range of its holder. The holder's range ends at the last mention of its own name, here `cell.set` itself, so the entry `cell` holds `y` is dead when `k.get()` is read. Making a borrow of a holder extends the entries that the holder has at that moment (`_lb_extend_holder_joins`). An entry made while the borrow is live is not extended.

## Fix direction

The entry lives at least as long as each live borrow of its holder. This only adds loans.
