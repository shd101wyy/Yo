# A store through a capture reads what a captured cell holds at the literal

**Severity:** S1 — a use after free in safe code that `yo check` accepts.

**Status:** Fixed in v0.2.96: the loan-facts pass decides (`plans/backlog/LOAN_FACTS_PASS.md` §8.5, item 2) and refuses it. Tests: `tests/origins/facts/review/captured-cell-filled-after-the-literal.yo` (E0911).

**Found:** 2026-12-23, by the review of the loan-facts design (the closure form); the `io.async`, `gen`, `coro` and by-value-state forms by lane `v93-capture-store-join`.

## Reproducer

```yo ignore
mut(slot) := Option(&str).None;
cell := Cell(Option(&str)).new(.None);
(mut(c) : Impl(FnMut() -> unit)) = ({ s : &mut slot, k : &cell }() => {
  s.* = k.get();
});
{
  y := L();                      // a heap string
  cell.set(.Some(y.as_str()));
  c();
  cell.set(.None);
};
match(slot, .Some(r) => println(`OUT: ${r}`), .None => ());
```

`yo check` returns 0 with a compiler built from develop on 2026-12-23, and under `--sanitize address` the program is a heap-use-after-free. With `cell.set` before the literal it is E0911, and so is the program without the closure.

Each of these is accepted and is a heap-use-after-free too:

- the same body in an `io.async`, a `gen` and a `coro` that runs or resumes after the `cell.set`;
- a store through a local (`t := k.get(); s.* = t`), through a named function, through a nested literal, a push into a captured `ArrayList`, and a store into another captured cell;
- a cell in a field of a captured struct, and a cell whose type spells its origin (`Cell(Option(&(str, x)))`), also when `x` is written afterwards;
- no store at all: a `gen` or a `coro` that keeps `k.get()` in a local across a `yield`, and an `FnMut` that keeps it in a by-value capture between two calls.

## Root cause

A store through a capture joins the outer place once, where the literal ends (`apply_capture_store_joins`, `src/evaluator/utils.yo`). The root `k` is mapped to the outer place `cell`, and `cell` is expanded to what it holds at that point: `[n2b] join-register slot: … ground=[cell(imm), x(imm), y(imm)]` when the store comes first, only `cell` when it comes later. A captured place is frozen while the closure lives, so what it holds cannot change, except behind an `UnsafeCell`. The forms without a store lean on the same freeze.

## Fix direction

A wall that fails closed (VERDICTS-130 §5): a literal may not capture a place that reaches an `UnsafeCell` whose content can hold a borrow that is not `static`. No code in `src/` or `std/` was found to write such a capture by text search.
