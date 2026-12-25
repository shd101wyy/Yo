# YIR: a C function of a module value, used as a value, is read out of the compile-time namespace

**Severity:** S2 — the form names an object that the program does not have. The lowering is off by default, and the C the compiler emits today is right.

**Status:** FIXED 2026-12-25 on `v0294/ir-spine`: `build.yo` asks `extern_ref` for an atom (`_lower_atom`) and for a path (`_lower_member`) before it lowers either. Regression test: the function `held` of `tests/yir/dump/calls/externs.yir`.

`YO_YIR=dump yo check` on

```yo
pragma(Pragma.AllowUnsafe);
C :: c_include("<stdlib.h>", abs : (fn(n : i32) -> i32));
apply :: (fn(f : (fn(n : i32) -> i32), n : i32) -> i32)(f(n));
as_value :: (fn(n : i32) -> i32)({
  apply(C.abs, n)
});
export(as_value);
```

lowers the argument to

```text
_2 temp : &module (abs : fn(n : i32) -> i32)
s0  _2 = use(static source_namespace_extern_…(abs: <unknown: fn(n : i32) -> i32>))
s1  _0 = call apply(copy _2.*.f0, copy _1)
```

No object holds a module's namespace when the program runs. Named bare (`{ abs } :: c_include(…)`, `apply(abs, n)`) the body stops as "unlowered: (extern function value)".

## Cause

A C function has no known value, so `C.abs` is lowered as any field read, and its receiver `C` is a constant that gets a static object.

## Fix

Both forms are the operand `fn` of a table entry with the extern's linkage: `extern_ref` in `src/evaluator/yir-build/calls.yo`, to be asked before a path is lowered (`build.yo`) and where `places.yo` gives up on an extern function. Test: the function `held` of the program `externs` in `tests/internal/yir-build-calls.test.yo`.
