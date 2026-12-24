# The `Io` receiver of `await` and `spawn` runs twice when it is a call, and after the argument

**Severity:** S1 — a side effect runs twice and in the wrong order in safe code, with no diagnostic.

**Status:** fixed (v0.2.94). **Found:** 2026-12-23 by the `ir-decisions` lane, reading `src/codegen/exprs/await.yo` at `177afb9393`;
run on `coord-logs/v93/s1/k2-b` (`ir-decisions-probes/p12.yo`).

## Reproducer

```yo
{ println } :: import("std/fmt");
{ yield_now } :: import("std/async/waker");
get :: (fn(io : Io) -> Io)({
  println("get io");
  io
});
mk :: (fn(n : i32, io : Io) -> Impl(Future(i32)))({
  println("make");
  io.async((e : Io) => {
    e.await(yield_now(e));
    n
  })
});
main :: (fn(io : Io) -> unit)({
  _a := get(io).await(mk(i32(1), io));
  h := get(io).spawn(mk(i32(1), io));
  _b := h.await();
});
export(main);
```

Expected, for each of the two calls: `get io`, `make`. Actual, for each: `make`, `get io`, `get io`.

| Site | `get io` printed | Order |
| --- | --- | --- |
| `get(io).await(f)` outside a task | twice | after the argument |
| `get(io).spawn(f)`, outside and inside a task | twice | after the argument |
| `get(e).await(f)` inside a task | once | after the argument |

## Cause

`generate_await` generates the argument first (`future_code`, :105), then the `Io` for the `run_until` entry
(`io_vtable_lowering_code`, :210), and `emit_io_injection(&args, …)` (:213) generates the same receiver again to store it
in the future. The `spawn` lowering does the same (by reading).

## Fix

The operands of an `await` or a `spawn` are its receiver, then its future (`io_call_operands`, `src/codegen/exprs/await.yo`).
`io_operand_code` generates the receiver once, before the future, and both readers (the injection into the future and the
table entry) take that code. A receiver whose C is itself a call (an index) goes through `spliced_code_once`; one that a
later operand could change, or that a suspension separates from its use, goes through `sequence_operand`, whose frame slot
`_collect_operand_holds_walk` lays out. Test: `tests/async/io-receiver-once.test.yo`.
