# A parameter default of a C integer type cannot be written

**Severity:** S3 — a parameter typed with a C interop integer type (`int`, `long`, …) cannot have a `?=`
default in any spelling, so an `extern("C", …)` binding in C's own types cannot use rule 1 of the
default-parameter ruling; spelling the parameter `i32`/`i64` works.

**Found by:** the default-parameter ruling's D-1 (lane v86-defaults, 2026-12-08), writing
`tests/extern-default-parameter.test.yo` against `strtol`'s C signature.

## Reproducer

`tmp/fixme.yo`:

```yo ignore
f :: (fn((b : int) ?= 10) -> int)(b);
g :: (fn((b : int) ?= int(10)) -> int)(b);
```

## Observed

The tree binary of `v0286/defaults-d1` and the v0.2.84 seed agree:

```text
error: Incompatible default value type:
- Expected: int
- Got     : i32
  --> tmp/fixme.yo:1:23
```

and, for `g` alone:

```text
error[E1105]: The default of parameter "b" is not a compile-time known value: int(10) is evaluated at runtime, and a ?= default must be known at compile time.
```

`(b : i64) ?= 10` checks.

## Root cause

A C interop integer type is runtime-only (`k :: int(10)` is "Expected \":=\" instead of \"::\" for
value type \"int\" which can only be used at the runtime"), so `int(10)` has no compile-time value and
is E1105. A bare literal is a `comptime_int`, and `convert_comptime_type_to_runtime_type_with_expected`
(`src/types/env-lookup.yo`) turns it into `i32` whatever the expected type, so the default check in
`evaluate_function_parameter` (`src/evaluator/types/function.yo`) compares `i32` with `int`. The
mismatch is also an uncoded error.

## Next step

Decide whether a `comptime_int` default converts to the parameter's C integer type (as an argument
does), or whether a C integer `int(n)` is a compile-time value; either makes `(b : int) ?= 10`
legal. The test is the reproducer above checking, plus an `extern("C")` default in C's types run in
`tests/extern-default-parameter.test.yo`.
