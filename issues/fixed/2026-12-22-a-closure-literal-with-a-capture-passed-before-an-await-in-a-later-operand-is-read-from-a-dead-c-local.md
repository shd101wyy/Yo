# A closure literal with a capture, passed before an `await` in a later operand, is read from a dead C local

**Severity:** S1 — silently wrong results: after the resume the closure's captures are whatever the new stack frame holds.

Found 2026-12-22 by lane `v92-reflend-spill`, on v0.2.91; fixed on the same branch.

## Reproducer

```yo
{ yield_now } :: import("std/async/waker");
{ println } :: import("std/fmt");
call :: (fn(f : Impl(Fn(x : i32) -> i32), k : i32) -> i32)(f(k));
later :: (fn(io : Io) -> Impl(Future(i32)))(
  io.async((io : Io) => {
    io.await(yield_now(io));
    i32(1)
  })
);
main :: (fn(io : Io) -> unit)({
  f := io.async((io : Io) => {
    (base : i32) = i32(5);
    n := call({ base }(x) => (x + base), io.await(later(io)));
    println(&n);
  });
  io.await(f);
});
export(main);
```

Expected `6`.

## Cause

The literal is emitted as a C local of the step function, `__capture_<fid>_<n>`, and the call after the resume passes that local. The step returned at the `await`, so the local's initialization belongs to a frame that is gone.

`sequence_operand` (`src/codegen/exprs/other-fn-call.yo`) holds an operand's temp in the task's slot when a later operand suspends, but `_operand_code_is_c_temp` did not know the `__capture_…` name, so the operand was left as it was. A literal with an owning capture has a named temp with a slot of its own and was right, except at a slot generic in the closure's result, where the hold's type was the abstract `Impl(...)` (`void*`) and the C did not compile.

## Fix

`_operand_code_is_c_temp` accepts the capture local, and `operand_hold_type` gives a closure literal its capture struct. One function types the slot for a literal passed by value and for one lent by address.

Tests: `tests/ref-of-ref.test.yo`, "a closure literal by value, before an await in a later operand", "a closure literal lent by &, before an await in a later operand".

Fixed since: `issues/fixed/2026-12-22-a-closure-literal-with-an-owning-capture-by-value-at-a-generic-result-slot-before-an-await-is-a-void-pointer-slot.md`.
