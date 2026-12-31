# An assignment to an indexed place runs the index before its right side

**Severity:** S3 — the order in which the two sides of an assignment run depends on the form of the target. No value is lost and nothing is unsafe; a program whose index and right side both have effects sees them in the order that no other target has.

**Status:** fixed in v0.2.98 by the new printer; the old one went in v0.2.99. Tests: `tests/c-of-lowered-bodies.test.yo`, `tests/operand-order.test.yo`.

**Found:** 2026-12-24, by the coordinator, while checking the change of the order. v0.2.92 does the same.

## Reproducer

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
S :: struct(a : i32);
ix :: (fn() -> usize)({
  println("target");
  usize(0)
});
slot :: (fn(s : &mut S) -> &mut i32)({
  println("target");
  &mut s.a
});
rv :: (fn() -> i32)({
  println("right");
  i32(4)
});
main :: (fn() -> unit)({
  mut(s) := S(a : i32(0));
  mut(xs) := ArrayList(i32).new();
  xs.push(i32(1));
  slot(&mut s).* = rv(); // right, target
  xs(ix()) = rv(); // target, right
});
export(main);
```

The same holds for an `Array` (`ar(ix()) = rv()`), and for a right side that reads through a call's reference.

## The rule

`plans/backlog/LOWERED_IR.md` decides it for YIR: an assignment is its right side, then the save of the old value, then the store. A call in the target, an index's argument included, runs after the right side. Rust has the same order.

## Root cause

Read from the source, not traced: `generate_assignment` (`src/codegen/exprs/assignment.yo`) renders the target before the right side, and an index call's argument is emitted as a statement of its own while the target is rendered. Only the target's last call waits in the text that is spliced after the right side.

## Fix

With YIR's assignment (v0.2.95, the `bind` family); the C emitter takes it when the default flips. The release notes of that version name the change.
