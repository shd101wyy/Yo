# The end of a task drops a temporary that was never stored

**Severity:** S1: a `Drop` runs on zeros in safe code and can follow a null handle. The task needs no abort.

**Status:** fixed (v0.2.95).

Found on 2026-12-26 by a test of `issues/fixed/2026-11-05-an-aborted-task-drops-a-temporary-s-slot-before-it-is-stored.md`. v0.2.94 has it.

## Reproducer

```yo
{ println } :: import("std/fmt");
{ yield_now } :: import("std/async/waker");
C :: struct(n : i32, at : Rc(i32));
impl(
  C,
  Drop(
    drop : (fn(self : &mut Self) -> unit)({
      v := self.at.*;
      println(`drop ${v}`);
    })
  )
);
see :: (fn(c : &C, n : i32) -> i32)(c.n + n);
soon :: (fn(io : Io) -> Impl(Future(i32)))(
  io.async((io : Io) => {
    io.await(yield_now(io));
    i32(1)
  })
);
task :: (fn(io : Io) -> Impl(Future(i32)))(
  io.async((io : Io) => {
    mut(sum) := i32(0);
    sum = (sum + see(&C(n : i32(1), at : Rc(i32).new(i32(7))), io.await(soon(io))));
    io.await(yield_now(io));
    sum
  })
);
main :: (fn(io : Io) -> unit)({
  r := io.await(task(io));
  println(`${r}`);
});
export(main);
```

```text
AddressSanitizer: SEGV on unknown address 0x000000000008
```

The same in a `gen` body with a `yield` in place of the `await`. These are right: the statement inside a block of
its own, a body that ends in a `return`, and the call bound first (`x := see(..); sum = (sum + x)`).

## Root cause

The operand of an operator is evaluated more than once, and each evaluation mints a temporary for `C(..)` and
schedules its drop at the end of the body. One of them is emitted and stored. A block's end skips the drop of a
temporary that was never declared (`_emit_one_deferred_drop`, `src/codegen/exprs/begin.yo`). The end of a task's or a
generator's body (`src/codegen/async/state-machine.yo`) had no such test, and both temporaries have slots.

## Fix

The drop of a temporary at the end of the body is run only while its slot's move flag says that it holds a value, as at
every other exit.

Tests: `tests/async/aborted-temporaries.test.yo`, "the end of the body drops only the temporary that was stored".
