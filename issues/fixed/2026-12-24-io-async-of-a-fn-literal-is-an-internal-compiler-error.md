# `io.async` of a `fn` literal is an internal compiler error

**Severity:** S2 (a program that `yo check` accepts does not compile)
**Status:** FIXED 2026-12-25 on `v0295/io-async-fn-operand`.
**Found:** 2026-12-24, writing the tests of the double free under a run-time `ensures`

## Reproducer

```yo
{ println } :: import("std/fmt");
main :: (fn(io : Io) -> unit)({
  x := io.await(io.async((fn(_e : Io) -> (r : i32))(i32(4))));
  println(&x);
});
export(main);
```

`yo check` passes; `yo compile` ends with

```
error[E1301]: internal compiler error: no CAPTURE type for io.async sync path
```

A body with an `await` in it ends the same way. The arrow form `io.async((e : Io) => i32(4))` compiles.

## Cause

The emitter reads the operand's capture struct from its `ExprInfo` (`expr_info_capture_type`, `src/codegen/exprs/async.yo`). A
`fn` literal captures nothing and has no such record, and the emitter has no path for that. A contract on such a literal does
not get this far
(`issues/fixed/2026-12-24-a-contracted-function-literal-is-rejected-as-the-argument-of-io-async.md`).

## The other operands

`yo check` accepts any function of an `Io` as the operand, and the emitter knew one, the `=>` literal:

| Operand | Before |
| --- | --- |
| `(fn(e : Io) -> i32)(…)`, a named function | E1301, "no CAPTURE type" |
| `(e : Io) -> …` | the same, and the future's result was typed `unit` |
| a function held in a local, a closure held in a parameter or in a local with its type | E1301, "no closure FUNCTION" |
| `Impl(Fn(e : Io) -> i32)(…)` | C with too few arguments |

## Fix

- A literal an `io.async` call is written with is that future's body, whatever its form (`note_io_async_body_site`,
  `src/expr-traversal.yo`). It has the record of a closure that captures nothing, its await points are recorded
  (`register_await_points`, `src/evaluator/async/await-analysis.yo`), and so it suspends at them.
- Any other operand is a value: the future holds it, a function pointer or a closure's record, and calls it when it
  starts (`src/codegen/exprs/async.yo`). An `await` inside such a function runs the event loop until it is done, as in
  every call of a function that is not a future's body.

Regression test: `tests/async/io-async-operand.test.yo`.
