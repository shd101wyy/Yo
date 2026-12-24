# A destructuring of a run-time value at the top level of a module is undeclared in the C

**Severity:** S2 — a program that `yo check` accepts fails at the C compiler.

**Status: FIXED** in v0.2.94 (#2723): the statement is E0410
(`tests/cli-cases/a-top-level-statement-nothing-runs-is-e0410`).

**Found:** 2026-12-24, by lane `v0294/ir-roots` (develop `b8d6b1d679`, x86_64 Linux).

## Reproducer

```yo
{ println } :: import("std/fmt");
P :: struct(a : i32, b : i32);
_p :: (fn() -> P)(P(a : i32(1), b : i32(2)));
{ a, b } := _p();
main :: (fn() -> unit)({
  println(&(a + b));
});
export(main);
```

```text
error: use of undeclared identifier '__yo_v_a'
error: use of undeclared identifier '__yo_v_b'
```

## Root cause

The module walk (`_evaluate_anonymous_module_begin_exprs_inner`,
`src/evaluator/values/anonymous-module.yo`) records a `:=` for the module's initialization only when its
left side is an atom. A destructuring is neither recorded nor refused, so nothing declares or stores its names.

## Fix

Record it as the other module-level bindings are, one global a name, or refuse it with a diagnostic that
says to bind the value and read its fields.

## Test

The program above: it prints 3, or it is refused with a code.
