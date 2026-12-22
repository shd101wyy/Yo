# An `Allocator` or `Io` stored through a shared receiver (`Cell.set`) outlives its state

**Severity:** S1: code without `unsafe(...)` checks clean and reads freed memory.

- **Status:** open. Closes when the flow rule is deleted with UA-B (VERDICTS-133), not by widening the gate: `Allocator.from_raw` becomes the one door, and its caller writes `unsafe(...)`.
- **Found:** 2026-12-23, by the design review of the raw-pointer flow rule. Reproduced with the published v0.2.91.

## Reproducers

`counting-allocator.yo` is `tests/fixtures/counting-allocator.yo`: `Counting` is an allocator whose `Allocator` points at the `Counting` value.

```yo
{ Counting } :: import("./counting-allocator.yo");
{ Cell } :: import("std/sync/cell");
main :: (fn() -> unit)({
  keep := Cell(Allocator).new(Allocator.global());
  {
    mut(c) := Counting.new();
    keep.set(c.allocator());
  };
  b := Box.new(i32(7), alloc : .Some(keep.get()));
  _ := b;
});
export(main);
```

`yo check` accepts it. Under `--sanitize address` it is a stack-use-after-scope. The same store by assignment or by `keep.push(c.allocator())` is rejected with "carries a raw pointer in its representation".

`Io` has the same hole. With a module-level `G : Cell(Option(Io))`, `G.set(.Some(io))` is accepted, while `G = .Some(io)` on a module-level `Option(Io)` is rejected.

A block that outlives the state is accepted too, and never was covered (VERDICTS-79, hazard 1):

```yo
{ Counting } :: import("./counting-allocator.yo");
make :: (fn() -> Box(i32))({
  mut(c) := Counting.new();
  Box.new(i32(7), alloc : .Some(c.allocator()))
});
main :: (fn() -> unit)({
  b := make();
  _ := b;
});
export(main, make);
```

std's `Watcher` (`std/fs/watch.yo`) keeps the `Io` it was opened with as two words, `_io_ctx` and `_io_vtable` (`issues/2026-11-25-a-stream-combinator-on-a-type-reaching-a-future-returning-fn-field-calls-an-unemitted-function.md`), and its `Drop` calls through them. The rule does not see an `Io` there, so a `Watcher` opened on a Yo-written `Io` may outlive that `Io`'s state. It is the one std type found that holds such a handle unseen: every other private pointer in `std/` belongs to an owner, a counted handle, a guard that never leaves its function, or a static region (census of 2026-12-23).

## Root cause

`require_raw_ptr_arguments_outlive_written_places` (`src/evaluator/exprs/assignment.yo`) judges a call argument only against the call's `&mut` places. `Cell.set` takes `&self` and writes through an `UnsafeCell`, so it lists no place. A handle with a reference field is judged on this route (E0911: `tests/origins/unsound/handle-with-a-reference-set-into-an-outer-cell.yo`), because it carries an origin; `Allocator` and `Io` carry none.

## Fix direction

VERDICTS-133: delete the rule, `flow_rule_judges` and the two names with it. `Counting.allocator` then takes `state : *Self`, so the caller's `unsafe(...)` makes the promise. Until then `docs/en-US/MEMORY_SAFETY.md` says that a store through a shared receiver is not checked.
