# `io.async` of a `fn` literal is an internal compiler error

**Severity:** S2 (a program that `yo check` accepts does not compile)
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
(`issues/2026-12-24-a-contracted-function-literal-is-rejected-as-the-argument-of-io-async.md`).
