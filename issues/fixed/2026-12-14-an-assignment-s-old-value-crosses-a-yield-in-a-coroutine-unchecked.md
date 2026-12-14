# An assignment's old value crosses a `yield` in a coroutine body unchecked

**Severity:** S1 — accepted programs read a resume argument after its lender's borrow ended (ASan: SEGV / `stack-use-after-scope`).

**Status: FIXED** on `v0289/coro` (round 2 of the C-1 review fixes, 2026-12-14), before C-1 merged; verified on the round-2 stage 1 (`v89-coro-logs/r2-s1.yo`, built from `cc39cabc9`).

Found by the second reader of `v0289/coro` (`824cfc4e3..48d51b027`, finding F-A); confirmed on the round-1 stage 1 (`v89-coro-logs/fx-s1.yo`, built from `53a7db573`).

## Symptom

An assignment's value is the value it replaces (`previous := (x = y)`, `tests/basic.test.yo`). With a `yield` on the right, the assignment takes that old value after the body resumes, so the old value lives across the `yield`. Nothing checked it when the value flows out of the assignment.

Scenario 1, no drop glue (`tmp/fixme.yo`):

```yo
{ println } :: import("std/fmt");
World :: struct(load : i64);
Feed :: struct(world : &World, n : i64);
feeder :: (fn() -> Impl(Coroutine(Feed)(Yield := i64, Return := unit)))(
  coro((first : Feed) => {
    mut(f) := first;
    prev := (f = yield(i64(1)));
    println(&prev.world.load);
  })
);
main :: (fn() -> unit)({
  mut(c) := feeder();
  {
    w := World(load : i64(7));
    c.resume(Feed(world : &w, n : i64(0)));
  };
  v := World(load : i64(8));
  c.resume(Feed(world : &v, n : i64(1)));
});
export(main);
```

`yo check` accepts it; `--sanitize address`:

```text
==997660==ERROR: AddressSanitizer: SEGV on unknown address 0x000000000000 (pc 0x5555556cd246 bp 0x7bfff3ffeda0 sp 0x7bfff3ffe9e0 T1)
==997660==The signal is caused by a READ memory access.
```

Scenario 2, drop glue (`Watcher :: struct(w : &World)` with a `Drop` that reads `self.w.load`), the assignment the tail of a block:

```yo ignore
coro((first : Watcher) => {
  mut(h) := first;
  {
    println(`s`);
    h = yield(i64(0))
  };
  ()
})
```

```text
==998838==ERROR: AddressSanitizer: stack-use-after-scope on address 0x7bffb37ff120 at pc 0x5555556d311d bp 0x7bfff3ffe810 sp 0x7bfff3ffe808
READ of size 8 at 0x7bffb37ff120 thread T1
```

## Root cause

C16's liveness walk (`_live_before`, `src/evaluator/builtins/gen.yo`) kept the old value of `x` in `x = yield(…)` live across the `yield` only when the old value is dropped right there: an immediate old-value drop, or the assignment's own temporary. It never asked whether the assignment's value is read. In scenario 1 the declaration reads it. In scenario 2 the block's tail statement gets no immediate drop (`begin.yo` skips the last statement); its value moves into the block's temporary (the tail's `variable_name` is cleared, `attach_temp_variable_to_expr` mints the block's own), and `_rho_temp_key` kills that temporary at the block node, so the assignment saw no live temporary and the old `h` was dropped after the resume, reading the dead world.

## Fix

The walk now knows which nodes' values are discarded (`_Liveness.discarded`: a block's statements but its last, a loop's body and step, and the tail of a block, a `cond` branch or a `match` arm whose own value is discarded; a `unit` value is read by nobody). Every other node's value is read, by its parent or by the temporary that holds it to its drop. An assignment to a ρ-binding whose value is read keeps the old value (`oldv|k`) live across the right side, so a `yield` there is E0942: "The value of this assignment to `f` is its old value, which carries the resume argument's origin and is used after this `yield`". A block's temporary that is live makes the block's value read, which follows the chain to its tail.

## Tests

`tests/coroutines.test.yo`, "an assignment's value is the old value, live across a yield in its right side (C16, E0942)": both scenarios, accepted before the fix. The model has no assignment-as-value form, so the rows are tests here, not corpus rows.
