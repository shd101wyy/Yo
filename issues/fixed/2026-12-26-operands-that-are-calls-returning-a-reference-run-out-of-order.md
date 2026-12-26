# Operands that are calls returning a reference run out of order

**Severity:** S1 — a program computes a wrong value, with no message. `store(&mut a(i), next(&mut i))` writes the wrong element.

**Status:** FIXED (v0.2.95). Test: `tests/operand-order.test.yo`.

## Reproducer

```yo
{ println } :: import("std/fmt");
store :: (fn(to : &mut i32, n : i32) -> unit)({
  to.* = n;
});
next :: (fn(i : &mut usize) -> i32)({
  i.* = (i.* + usize(1));
  i32(9)
});
main :: (fn() -> unit)({
  mut(a) := Array(i32, usize(3)).fill(i32(0));
  mut(i) := usize(0);
  store(&mut a(i), next(&mut i));
  println(`${a(usize(0))} ${a(usize(1))}`);
});
export(main);
```

It printed `0 9` and prints `9 0` now. The arguments of a call run in the order written, so the place is `a(0)`.

The same happens to a call that returns a reference:

| Program (`rm`, `am`, `bm`, `ar`, `br` print their names) | clang | gcc |
| --- | --- | --- |
| `store(am(&mut y), ar(&x).*)` | `ar am` | `ar am` |
| `copy(am(&mut y), bm(&mut z))` | `am bm` | `bm am` |
| `rm(&mut r).raise(ar(&x).*)` | `rm ar` | `ar rm` |
| `ar(&x).* + br(&x).*` | `ar br` | `br ar` |
| `store(am(&mut z), io.await(later(io)))` | `later am` | `later am` |

And `takes(unit_of(&mut s))`, a call that returns `&mut unit` lent to a parameter, was not run at all.

## Cause

C gives the arguments of a call no order, and an operand that needs C statements emits them while it is generated. `sequence_operand` (`src/codegen/exprs/other-fn-call.yo`) therefore copies an operand into a local when a later operand may change what it reads. It missed these operands in three ways:

- `_operand_may_write` took the operands of a node from the evaluator's rewritten form and its shape from the written one. `ar(&x).*` is rewritten to the call `ar(&x)`, so the call was read as a dereference step over `&x`, which writes nothing. `_place_evaluation_runs_a_call` and three more readers had the same mismatch.
- An operand passed by address was left as it is. That is right for a place with a name, whose address does not change. The address of a place that a call names, or that an index or a computed raw pointer finds (`base.add(i).*`), was taken after the later operands had run.
- An operand whose code still runs a call was kept inline when the later operands only read.

A `unit` place has no address, so a null pointer was passed in place of the call.

## Fix

- The shape and the operands are read from the same node.
- The address of a computed place is taken where the operand is evaluated (`_address_before_later_operands`), into a local, or into a slot of the task's frame when a later operand suspends.
- An operand whose code still runs a call is copied before a later operand that is no literal.
- A `unit` place runs its call as a statement for a reference parameter too.
