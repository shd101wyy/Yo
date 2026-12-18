# A missing member read on a type (`f64.PI` without `std/math`, `S.FOO`) has no error code

**Severity:** S3 — a diagnostic names neither the member nor the fix and carries no E-code; read on its own it says the expression was evaluated and came out wrong.

- Filed: 2026-12-18 by lane v91-gh-eval, from GitHub issue #2524 (found by markdown-yo's crossnote port).
- Status: fixed.

## Reproducer

```yo
{ println } :: import("std/fmt");

f :: (fn() -> f64)({
  (x : f64) = f64.PI;
  x
});
g :: (fn() -> f64)(f64.MAX);

main :: (fn() -> unit)({
  println(`${f()} ${g()}`);
});

export(main);
```

The GitHub issue's `a.yo` and `b.yo` (each function on one line) report:

```text
error: Failed to evaluate right-hand side of assignment: (f64.PI)
  --> a.yo:3:37
error: Last expression in "begin" is not evaluated correctly:
(f64.MAX)
  --> b.yo:3:23
```

Every `std/math` constant (`PI`, `MAX`, `INFINITY`, `NAN`, …, on `f32` and `f64`) does this, and so does any
member read on a type that has no such member: `i32.FOO`, `S.FOO` on a struct `S`, `f64.sqrt` read as a value. A
method call in the same file (`x.sqrt()`) gets E0610 with the `std/math` hint.

A second bug on the same path: a static member read above the `impl` that declares it,
`(x : i32) = S.FOO;` above `impl(S, FOO : i32(3))`, failed the same way. `::` definitions and `impl`
registration are order-independent (`plans/reference/LAZY_TOPLEVEL_BINDINGS.md`), and a method call above its
`impl` is forced; this member read was not.

## Root cause

`_evaluate_property_access_node` (`src/evaluator/exprs/property-access.yo`) resolves `T.name` on a type value
through the type's fields, its impl registry and the generic impls. When none answers it returns the node with no
`ExprInfo`, leaving the miss to `function.yo` on the assumption that the access is a method callee. Outside callee
position nothing else resolves it, and the enclosing form reports the absent `ExprInfo`: `begin.yo`'s post-loop
check, `assignment.yo`'s RHS check, `:=`'s "Failed to evaluate, got". The value-receiver path (`p.xx`) had the same
hole and was fixed by making the miss E0406 outside callee position
(`issues/fixed/unknown-struct-field-has-no-diagnostic.md`); the type-receiver arms (primitive, array or slice
type, struct, union) were not. No arm forced the type's pending impls on the miss either.

## Fix

A new `_type_member_miss`, reached from the primitive arm (after the `Self` working-trait fallback) and from the
struct-or-union arm, when the access is not a callee (`is_dot_callee`) and no member of that name exists at all:
it forces the pending impls of the type's head that declare the name and evaluates the access again; otherwise it
raises E0406, `No member "PI" on the type f64: it has no field, constant or method with that name.`, with
`float_constant_import_hint` (`src/diagnostics.yo`) as the help on `f32`/`f64`: "the float constants (`PI`, `MAX`,
`INFINITY`, `NAN`, ...) and math methods are registered by `std/math`, which exports no names: add
`import("std/math");` to the file". E0406 rather than E0610: this is a member read, not a call, and E0406 is the
code of the same miss on a value receiver. `yo explain E0406` now names the type-member case.

Tests: `tests/cli-cases/a-float-constant-without-std-math-names-the-import` (the reproducer: E0406 and the hint),
`tests/lazy-toplevel-bindings.test.yo` "a static member read above the impl that declares it", and the
`comptime_expect_error` cases in `tests/lazy-toplevel-bindings.test.yo` for a struct and a primitive member miss.
