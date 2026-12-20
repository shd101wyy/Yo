# A consuming `for(xs, …)` cannot name `produced(xs)` in its invariant: the clause reads a moved value (E0901)

**Severity:** S3 — a documentation and coverage gap, not a wrong answer: the manual lists `for(xs, …)` beside `for(&xs, …)` as a verified list walk with `produced(xs)` available, and its `copy` example was written that way, but the clause is rejected before the verifier runs. The read walk `for(&xs, …)` works and is what every fixture uses.

- Filed: 2026-12-20 (lane loop-clauses-impl, while moving the manual's examples to the head form of [`VERDICTS-123`](../plans/verdicts/VERDICTS-123-loop-clauses-in-the-head.md)).
- Status: open. The manual's example now shows the read walk, which proves; the prose and the subset table still name the consuming form.

## Reproducer

```yo
{ ArrayList } :: import("std/collections/array-list");

copy :: (fn(xs : ArrayList(i32), ensures(seq_of(r) == seq_of(xs))) -> (r : ArrayList(i32)))({
  mut(out) := ArrayList(i32).new();
  for(xs, invariant(out == produced(xs)), x => {
    out.push(x);
  });
  out
});
export(copy);
```

```text
$ yo verify tmp/fixme.yo --std-path ./std
error[E0901]: use of moved value: `xs`
   --> tmp/fixme.yo:5:37
   |
 5 |   for(xs, invariant(out == produced(xs)), x => {
   |                                     ^^
note: value moved here
   --> tmp/fixme.yo:5:7
   |
 5 |   for(xs, invariant(out == produced(xs)), x => {
   |       ^^
```

The same program with the clause leading the body (the form before VERDICTS-123) fails the same way on develop `e23841df09` (a binary built from it, 2026-12-19): the error is not new with the head form.

## Root cause

`for(xs, …)` desugars to `{ mut(it) := xs.into_iter(); while(true, invariant(…), { … }) }` (`_desugar_for_call`, `src/expr.yo`), so `xs` is moved into the iterator before the loop. The invariant is typed after that move, and a read of `xs` in it, although it is a specification read that emits no code, is checked as a use of a moved value. The function's `ensures(seq_of(r) == seq_of(xs))` names the same moved parameter and is accepted.

The verifier's rule itself has no such limit: `_for_term` (`src/verifier/vc.yo`) models the walk over the list variable by a ghost index, whichever of the three forms the source is written in.

## What the manual says

`docs/en-US/FORMAL_VERIFICATION.md`, "Verified `for` loops: `produced`" and the subset table ("`for` over an `ArrayList` variable, `for(xs, …)` or `for(&xs, …)`, with `produced(xs)` available in its optional `invariant(...)` clause"), and the same text in `docs/zh-CN`. A consuming `for(xs, …)` verifies when its invariant does not name `xs`; with `produced(xs)` it does not compile.

## Options

1. A specification read of a moved value in a loop clause is the value the loop began with (as `old(...)` is for a function), so `produced(xs)` is accepted in a consuming `for`.
2. The manual and the table say that `produced(xs)` needs the read walk, and the consuming form verifies without it.

Option 2 is a documentation change; option 1 changes what a clause may read and belongs with the `for` work of [`VERIFIED_FOR_LOOPS`](../plans/backlog/VERIFIED_FOR_LOOPS.md).

## Found beside it

The manual's `sum_to` example (and its copy in `plans/backlog/PROOF_KERNEL.md` §3) bound `i` and `acc` with `:=` and assigned them, which is E0917; both are `mut(i)` and `mut(acc)` now. The manual's fragments (blocks with no `export(`, `test(` or `main ::`) are not compiled by `scripts/check-docs.py`, which is how both went unnoticed.
