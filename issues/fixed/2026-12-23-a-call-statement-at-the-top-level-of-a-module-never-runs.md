# A call written as a statement at the top level of a module is accepted and never runs

**Severity:** S2 — the statement disappears without a diagnostic

**Status: FIXED** in v0.2.94.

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

**Fix** (v0.2.94): the walk refuses a statement it did not record for the
module's initialization when the statement has no compile-time value (E0410,
`_reject_statement_nothing_runs`). The diagnostic names `main` as the place for
it. The rule reads the walk's own record, not a list of forms, so an `if`, a
`while`, a block, an assignment to a field or an element and a destructuring of
a run-time value are refused with it. Running such a statement at initialization
would give the order of imports a meaning.

Two of these forms have an issue of their own, filed by the lowered-IR lane:
"An assignment to a field of a module-level binding, written at the top level,
never runs" and "A destructuring of a run-time value at the top level of a
module is undeclared in the C", both of 2026-12-24.

## Test

`tests/cli-cases/a-top-level-statement-nothing-runs-is-e0410`: one file for each
form, and one with the statements that stay.
