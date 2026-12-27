# YIR refuses a future that borrows its captures where a generic function takes it

**Severity:** S3 — a body has no lowered form: under `YO_YIR=all` the compile ends with a fault. Without the knob nothing changes, the C is right.

**Status:** fixed (8981f9cd1f). The reproducer lowers with no fault, and a survey (`YO_YIR=survey`) of the language tests has no fault left of this kind. Three bodies of the tests had it: `tests/async/combinators.test.yo:782`, `tests/http/http.test.yo:1406` and `:1424`, each a `timeout(io.async({ &x }(…) => …), …)`.

## Reproducer

```yo
{ ArrayList } :: import("std/collections/array-list");
passed :: (fn(generic(T : Type), f : Impl(Future(T)), io : Io) -> Impl(Future(T)))(io.async({ f }(io : Io) => io.await(f)));
main :: (fn(io : Io) -> unit)({
  seen := ArrayList(i32).new();
  _r := io.await(passed(io.async({ &seen }(io : Io) => seen.len()), io));
});
export(main);
```

`YO_YIR=dump yo check main.yo`, with the compiler of 8c48d44009:

```
[yir] fault V4: body main.yo:3:31#183118: s4: operand 0 has type Impl(Future(usize)), and the parameter has type Impl(Future(usize)) at s4
[yir] fault V7: body main.yo:3:31#183118: s4 copies _6, whose type Impl(Future(usize)) is not Copy at s4
```

An owned capture (`{ seen }`) has no fault, and neither has a future that is awaited where it is made.

## Root cause

A literal that borrows its captures is held in a temporary whose type hides the lowered record, with references for the captures (`_deliver_record`, `src/evaluator/yir-build/aggregates.yo`). The parameter's type is the one the evaluator gave the argument's node, whose record holds addresses. So V4 meets two types for one record. And the operand is a copy when the record is `Copy`, which a record of `&` alone is, while the future is not: V7.

## Fix

`_call_function` and `_call_self` (`src/evaluator/yir-build/calls.yo`) give the parameter the type of the future it receives (`_at_futures`) and move it (`_futures_moved`), as a call of the run time (`io.await`) did before. The program is `borrowing_passed` in `tests/yir/dump/suspend/awaits.yo`.
