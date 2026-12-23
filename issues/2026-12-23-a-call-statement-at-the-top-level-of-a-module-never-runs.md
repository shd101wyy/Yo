# A call written as a statement at the top level of a module is accepted and never runs

**Severity:** S2 — the statement disappears without a diagnostic

**Found**: 2026-12-23, checking whether `global_asm` was the only module-level
statement that is dropped (x86_64 Linux, the compiler of `v0293/train-b`).

```yo
{ println } :: import("std/fmt");
println(&i32(77));
main :: (fn() -> unit)({
  println(&i32(1));
});
export(main);
```

`yo check` accepts it, and the program prints `1` only.

**Cause**: `evaluate_anonymous_module_begin_exprs`
(`src/evaluator/values/anonymous-module.yo`, "Non-export expression") evaluates
the statement and records only bindings and assignments for the module
initialization (`record_module_level_init_expr`).

**Fix**: refuse a module-level expression statement that has no compile-time
value, with a diagnostic that names `main` or a module-level binding as the place
for the call. Running it at initialization would give the order of imports a
meaning.

## Test

A `tests/cli-cases/` program with the statement, expecting the diagnostic.
