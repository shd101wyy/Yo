# `%` on two `longdouble` values emits invalid C

**Severity:** S2 — a program that takes the remainder of two `longdouble` values passes `yo check` and
fails in the C compiler, on generated code.

**Status:** fixed; the same bug as `issues/fixed/2026-11-26-rem-on-a-longdouble-passes-check-and-emits-c-percent.md`.

**Found by:** lane v94-c-int-arith (2026-12-24), reading the `%` lowering beside the integer guards.

## Reproducer

```yo
{ println } :: import("std/fmt");
main :: (fn() -> unit)({
  a := longdouble(f64(7));
  b := longdouble(f64(2));
  r := (a % b);
  println(`r ${f64(r)}`);
});
export(main);
```

## Observed

`yo compile`, Linux x86-64:

```text
error: invalid operands to binary expression ('long double' and 'long double')
```

## Cause

`_mod_op` (`src/codegen/exprs/inline-fns.yo`) calls `fmodf` for `f32` and `fmod` for `f64`; `longdouble`
falls to the integer lowering, which emits C's `%`.

## Fix

Call `fmodl` for `longdouble`.
