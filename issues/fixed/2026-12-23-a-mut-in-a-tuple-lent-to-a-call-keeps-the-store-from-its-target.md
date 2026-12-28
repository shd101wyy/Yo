# A `&mut` in a tuple lent to a call keeps the store from its target

**Severity:** S1 — a use after free in safe code that `yo check` accepts.

**Status:** Fixed in v0.2.96: the loan-facts pass decides (`plans/backlog/LOAN_FACTS_PASS.md` §8.5, item 2) and refuses it. Tests: `tests/origins/facts/review/mut-in-a-tuple-lent-to-a-store.yo` (E0911).

**Found:** 2026-12-23, by lane `v93-capture-store-join`.

## Reproducer

```yo ignore
put :: (fn(generic(o : Origin), v : &(str, o), s : &mut Option(&(str, o))) -> unit)({ s.* = .Some(v); });

mut(y) := L();                   // a heap string
mut(slot) := Option(&str).None;
{
  mut(it) := (i32(1), &mut slot);
  put(y.as_str(), &mut it.1.*);
};
y = String.from("q");
match(slot, .Some(r) => println(`OUT: ${r}`), .None => ());
```

`yo check` returns 0 with a compiler built from develop on 2026-12-23, and under `--sanitize address` the program is a heap-use-after-free. It should be E0911 at `y = String.from("q")`. The store written directly, `it.1.* = .Some(y.as_str())`, is E0911.

## Root cause

`lend_through` (`src/evaluator/calls/function.yo`) finds what the argument points into (`lend-through &mut value (it.1): roots=[slot(mut)]`) and then writes the solved origins back into `it` alone (`write-back it: roots=[y(imm)]`). The entry dies with `it`, and `slot` never gets it. A direct store goes through `store_through_mut_join`, which writes to the targets of the reference.

## Fix direction

When the lent place crosses a dereference, the write-back also goes to the targets of that reference, as `flow_write_back_through` does. This only adds loans.
