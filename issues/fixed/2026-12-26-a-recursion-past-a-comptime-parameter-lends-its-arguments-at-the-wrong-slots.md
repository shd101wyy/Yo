# A recursion past a `comptime` parameter lends its arguments at the wrong slots

**Severity:** S2 (a program that `yo check` accepts is refused by the C compiler)
**Status:** FIXED 2026-12-26 on `v0295/recursive-generic-gen`
**Found:** 2026-12-26, fixing the recursive generators with a type parameter; the published v0.2.93 has it too

## Reproducer

```yo
{ println } :: import("std/fmt");
f :: (fn(comptime(U) : Type, n : i32, out : &mut i32) -> i32)({
  out.* = (out.* + n);
  if(n <= i32(0), i32(size_of(U)), f(U, n - i32(1), &mut out.*) + i32(1))
});
main :: (fn() -> unit)({
  mut(o) := i32(0);
  println(`${f(u8, i32(5), &mut o)} ${o}`);
});
export(main);
```

```text
error: incompatible integer to pointer conversion passing 'int32_t' (aka 'int') to parameter of type 'int32_t *'
```

Expected: `6 15`. With `comptime(U) : Type` as the last parameter it compiles.

## Root cause

A call made while its callee's own specialization is being evaluated is typed by the signature
`_in_progress_specialization_type` (`src/evaluator/calls/helper.yo`) builds. It kept the `comptime` parameters, which the
final signature leaves out, and the call passes the run-time arguments alone. So the emitter read the slot of each
argument one place too early and passed the `&mut` argument by value. In a generic function that returns an `Impl(...)` it
passed a value by address, because the slot of `U` is a borrow there.

## Fix

The in-progress signature leaves them out as well (`_runtime_signature`).

Regression tests: `tests/generic-recursion.test.yo`, and `_by_type` of `tests/generic-recursive-suspendables.test.yo`.
