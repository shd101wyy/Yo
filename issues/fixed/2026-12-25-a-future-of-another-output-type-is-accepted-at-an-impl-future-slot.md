# A future of another output type is accepted at an `Impl(Future(T))` slot

**Severity:** S2: a wrong program passes when the callee does not read the future's output; when it does, the error is reported
inside the callee instead of at the argument.

**Status:** fixed (v0.2.96).

- Filed: 2026-12-25, found by the twin table of `2026-12-25-a-parameter-built-over-a-type-variable-accepts-an-argument-of-any-type`
  (`issues/fixed/`): the hand-written non-generic parameter accepts it too, so this is not about generics.

## Reproducer

```yo
{ println } :: import("std/fmt");
wait :: (fn(x : Impl(Future(i32)), io : Io) -> i32)(io.await(x));
hold :: (fn(x : Impl(Future(i32))) -> i32)(i32(1));
main :: (fn(io : Io) -> unit)({
  println(&hold(io.async((_io : Io) => true)));
});
export(main);
```

It compiles and prints `1`. `wait(io.async((_io : Io) => true), io)` is refused, at the `io.await(x)` of `wait`:

```text
error[E0601]: Cannot unify incompatible types: "bool" and "i32"
  --> fut2.yo:2:55
  |
2 | wait :: (fn(x : Impl(Future(i32)), io : Io) -> i32)(io.await(x));
  |                                                       ^
```

Expected: E0601 at the argument in both. The method path gives it: `h.f0(io.async(…))` at `x : Impl(Future(A)), s : A`.

## Root cause (not traced to the end)

`Impl(Future(T))` is satisfied when the argument's type implements `Future`; the output type is not compared. A callable slot
has `function_value_slot_mismatch` (`src/evaluator/trait-checking.yo`) for this, and a future's slot has no such step.

## Test

`comptime_expect_error(hold(io.async(…)), …)` naming E0601, beside the same call with a future of an `i32`.

## Fix

The outputs are compared where both are known, for a declared parameter and for one that a type variable's solution gives
(`future_slot_output_mismatch` in `src/evaluator/trait-checking.yo`, called by `judge_future_argument`). The error is E0601 at the argument
and names both futures. Tests: `tests/async-future-parameter.test.yo`.
