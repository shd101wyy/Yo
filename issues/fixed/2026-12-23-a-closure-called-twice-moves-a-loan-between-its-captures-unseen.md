# A closure called twice moves a loan between its captures unseen

**Severity:** S1 — a use after free in safe code that `yo check` accepts.

**Status:** Fixed in v0.2.96: the loan-facts pass decides (`plans/backlog/LOAN_FACTS_PASS.md` §8.5, item 2) and refuses it. Tests: `tests/origins/facts/review/capture-flow-two-calls.yo` (E0911).

**Found:** 2026-12-23, by lane `v93-capture-store-join` while probing chains of holders.

## Reproducer

```yo ignore
mut(y) := L();                   // a heap string
x := L();
mut(slot) := Option(&str).None;
mut(h) := Option(&str).Some(x.as_str());
mut(g) := Option(&str).Some(y.as_str());
{
  (mut(c) : Impl(FnMut() -> unit)) = ({ s : &mut slot, k : &mut h, j : &g }() => { s.* = k.*; k.* = j.*; });
  c();
  c();
};
y = String.from("q");
match(slot, .Some(r) => println(`OUT: ${r}`), .None => ());
```

`yo check` returns 0 with a compiler built from develop on 2026-12-23, and under `--sanitize address` the program is a heap-use-after-free. It should be E0911 at `y = String.from("q")`: the second call stores into `slot` the borrow of `y` that the first one stored into `h`. The same body in a `gen` is E0911.

## Root cause

`apply_capture_store_joins` (`src/evaluator/utils.yo`) joins each captured place once, where the literal ends, in the order of the stores. `slot` takes what `h` holds before `h` takes what `g` holds. A closure that can be called more than once needs the joins repeated until no captured place gains a loan.

## Fix direction

Repeat the joins until no captured place gains a loan. This only adds loans. Related: [a store through a capture reads what a captured cell holds at the literal](2026-12-23-a-store-through-a-capture-reads-what-a-captured-cell-holds-at-the-literal.md), where the holder is a cell and its content may change outside the closure too.
