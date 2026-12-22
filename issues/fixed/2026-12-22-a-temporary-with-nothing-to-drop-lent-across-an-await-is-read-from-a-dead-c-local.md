# A temporary with nothing to drop, lent across an `await`, is read from a dead C local

**Severity:** S1 — safe code reads and writes a dead stack slot after the resume; without a sanitizer the result is a wrong value and no error.

Found 2026-12-22 by lane `v92-reflend-spill`. Present in v0.2.91.

## Reproducer

```yo
{ println } :: import("std/fmt");
{ yield_now } :: import("std/async/waker");
num :: (fn(io : Io) -> Impl(Future(i32)))(
  io.async((io : Io) => {
    io.await(yield_now(io));
    i32(1)
  })
);
five :: (fn() -> i32)(i32(5));
bump :: (fn(x : &mut i32, k : i32) -> i32)({
  x.* = (x.* + k);
  x.*
});
main :: (fn(io : Io) -> unit)({
  f := io.async((io : Io) => bump(&mut five(), io.await(num(io))));
  println(io.await(f));
});
export(main);
```

Prints `1`; expected `6`. `five()` is evaluated into a C local of the step function before the suspension, and the call after the resume takes that local's address: the resume jumped past its initialization.

The same slot is used when the future the callee returns holds the address: `io.await(frm(&mut i32(5), io))` with `frm(x : &mut i32, io : Io) -> Impl(Future(i32))` that awaits before it writes `x`.

```text
ERROR: AddressSanitizer: stack-use-after-return
```

A temporary that is a reference is the same: `&{ mkf(&a) }`, `&cond(... => mkf(&a), ...)` and `&idf(&a)` at a `&(&Foo)` slot. A field of such a temporary (`&mut mkfoo().n`) is too, and so is a field of a temporary that has a drop (`&mut mkd().n`): the slot lookup knew the temporary by its whole name only.

## Root cause

A temporary with a drop has a task slot, because its scope-end drop is a local of the state machine, and `_sm_lent_temp_slot` (`src/codegen/exprs/other-fn-call.yo`) lends that slot (`issues/fixed/2026-11-11-a-temporary-lent-before-an-await-in-a-later-operand-is-read-from-a-dead-c-local-after-the-resume.md`). A temporary with nothing to drop has none, so the lookup answered `.None` and the C local's address was passed. `collect_operand_holds` (`src/codegen/exprs/async.yo`) laid out a slot for the by-value operands before an `await` only.

## Fix

`collect_operand_holds` lays out a slot for every operand passed by address that may be such a temporary (`_collect_lent_holds`), and `lent_operand` stores the operand there when it is generated, before a later operand suspends, and lends the slot. Tests: `tests/ref-of-ref.test.yo`.
