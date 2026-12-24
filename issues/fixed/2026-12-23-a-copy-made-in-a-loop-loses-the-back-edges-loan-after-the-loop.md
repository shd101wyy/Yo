# A copy made in a loop loses the back edge's loan after the loop

**Severity:** S1 — a use after free in safe code that `yo check` accepts.

**Found:** 2026-12-23, by lane `v93-capture-store-join` while probing chains of holders.

## Reproducer

```yo ignore
mut(y) := L();                   // a heap string
x := L();
mut(prev) := Option(&str).None;
mut(cur) := Option(&str).Some(x.as_str());
mut(i) := i32(0);
while(i < i32(2), {
  prev = cur;
  cur = .Some(y.as_str());
  i = (i + i32(1));
});
y = String.from("q");
match(prev, .Some(r) => println(`OUT: ${r}`), .None => ());
```

`yo check` returns 0 with a compiler built from develop on 2026-12-23, and under `--sanitize address` the program is a heap-use-after-free. It should be E0911 at `y = String.from("q")`: from the second iteration on, `prev` holds the borrow of `y`.

The same holds in a `for`, in a nested loop, for a copy of `prev` made after the loop, and when the loans come from before the loop (`slot = h; h = g;`, where `g` borrows `y`).

## Root cause

A loop's body is evaluated once, so `prev` takes what `cur` holds in the first iteration. `_lb_loop_check_copies` (`src/evaluator/utils.yo`) finds the copies that the back edge gives a later loan, but `_lb_loop_judge_copy` checks only the accesses that the loop itself made. Nothing registers the loan for a holder that is read after the loop.

## Fix

At the end of a loop, `_lb_loop_keep_copy` registers the entry as a join of each such copy whose holder is declared before the loop and lives past it. The walk follows a copy of a copy, so a chain of holders gets the loan in every text order, however many back edges it takes. This only adds loans. A wall at the copy would refuse every correct `prev = cur` loop. Rows: `tests/origins/unsound/loop-copy-after*.yo`.
