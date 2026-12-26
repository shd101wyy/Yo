# An `ensures` at a `return` is checked before the drops of the body's locals run

**Severity:** S2 (a broken contract passes its check, and a valid one that a drop completes fails)
**Status:** FIXED 2026-12-25 on `v0295/ensures-after-drops`
**Found:** 2026-12-24, fixing the double free under a run-time `ensures`

## Reproducer

```yo
{ println } :: import("std/fmt");
Reset :: struct(r : &mut i32);
impl(
  Reset,
  Drop(
    drop : (fn(self : &mut Self) -> unit)({
      self.r.* = i32(0);
    })
  )
);
early :: (fn(a : &mut i32, k : i32, ensures(a.* > i32(0))) -> (r : i32))({
  _g := Reset(r : &mut a.*);
  if(k > i32(0), return(i32(1)));
  i32(2)
});
main :: (fn() -> unit)({
  mut(x) := i32(5);
  _ := early(&mut x, runtime(i32(1)));
  println(&x);
  y := early(&mut x, runtime(i32(0)));
  println(&y);
});
export(main);
```

```
0
ensures failed: (a.(*)) > i32(0)
```

The first call returns through `return` with `x == 0`: its contract is broken and the check passed. The second call takes the
plain tail and stops, as it should.

## Cause

`_checked_exit` (`src/evaluator/builtins/contracts.yo`) splices the check into the operand of the `return`:
`return({ (__yo_contract_ret_K : T) = v; <check>; __yo_contract_ret_K })`. The locals of the body are dropped after the
operand, so the check runs before their `Drop`s. At the tail the check stands after the body's block, whose locals are
dropped by then. `_g` also holds the exclusive borrow of what the clause reads.

The YIR builder lowers the spliced body, so its order was the same. A coroutine's `completes` had the same fault: its
checks stood before the `return` that completes it, at each `return`, at a failed `try` and at the end of the body.

## Fix

The order at a `return` is that of the body's end: the value, the drops of the body's own locals, the checks, then the
drops of the parameters. No value is lost, because what a clause can read outlives the body's locals: a parameter, a
capture, an `old(...)` snapshot, the exit's value.

- The emitter (`emit_drops_before_exit_check`, `src/codegen/exprs/return.yo`) and the YIR builder
  (`drops_before_exit_check`, `src/evaluator/yir-build/drops.yo`) place the return's drops of the body's locals before
  the first exit check in its value, and the `return` leaves them out.
- A coroutine's checks stand in the value of its `return`, as an `ensures`'s do (`_completion_stmts`,
  `src/evaluator/builtins/gen.yo`; `src/evaluator/builtins/try.yo`).

Regression tests: `tests/contracts-exit-after-drops.test.yo`, the cli case
`contracts-runtime-ensures-after-the-drops-at-a-return`, and `resets` of the YIR golden
`tests/yir/dump/lowered/checks.yo`.
