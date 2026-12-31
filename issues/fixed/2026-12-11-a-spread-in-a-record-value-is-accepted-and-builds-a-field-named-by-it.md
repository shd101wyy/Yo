# A spread in a record value is accepted and builds a field the program did not write

**Severity:** S2 — `yo check` accepts `.{ ... }` and `.{ ...(base), y : i32(9) }` and builds a record with a field named `...` or a synthetic `__field_…` field; `yo compile` of the same file then fails with an internal compiler error (E1301).

Status: fixed (GitHub #2401, VERDICTS-108 §2): a `...` in a record value or a constructor call is E0012.

## Reproducer

`tmp/fixme.yo` (VERDICTS-108 probe `spread10.yo`):

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
P :: struct(x : i32, name : String);
main :: (fn() -> unit)({
  base := P(x : i32(1), name : String.from("a"));
  q := .{ ...(base), y : i32(9) };
  println(&q.y);
  println(&base.x);
  r := .{ ... };
  _ := r;
});
export(main);
```

## Observed (seed v0.2.86, develop `bf1505a0f`)

`yo check tmp/fixme.yo` passes: `tmp/fixme.yo — evaluator OK`. The record `q` has the fields `__field_…_n0` and `y`, `base` is not consumed, and `r` has one field named `...`.

`yo compile tmp/fixme.yo --skip-c-compiler`:

```text
error[E1301]: internal compiler error: Failed to transpile part of main's body — the emitted C for "__yo_user_main" contains an untranspiled expression, so the program would run without it
```

The neighbouring spellings were rejected for unrelated reasons: `.{ y : i32(9), ...base }` was E0008 (a paren-less call), `P(...(base))` E0601 (`Expected i32, Given unit`), `P(y : i32(9), ...(base))` the uncoded `Type member "y" is already implemented.`, and `(q : P) = .{ ... }` the uncoded `Failed to find "..." in the type.`

## Root cause

Yo never had a record spread: the retired TypeScript compiler's spread arm was commented out ("hard to handle linear value in anonymous struct") and the self-hosted compiler never had one, but the grammar's `Field` rule still listed `'...' Expression`. The parser's `is_valid_struct_field_arg` (`src/parser.yo`) admits the `...` atom and a `...(e)` call as record fields, because the binder's `{ ... } := c` shares it. A dotted group therefore built a record from them: the `...` atom became a field named `...` (a pun), and `...(base)` a positional field whose value is the unresolved operator `...` applied to `base`, which the evaluator's soft fallback for unresolved operator names (`src/evaluator/exprs/identifer-and-operator.yo`) types as `unit` and codegen cannot emit.

## Fix

VERDICTS-108 §2 removes the form rather than implementing it. `record_spread_error` (`src/error.yo`) raises E0012 (`E_RECORD_SPREAD`) with the repair: move the value and assign the fields that change (`mut(q) := base; q.x = i32(1);`, a block where an expression goes), and a field default for a constant default.

- `parse_curly_bracket_expr` (`src/parser.yo`): a field of a `.{ … }` group that starts with `...` is E0012, before a trailing `...base` parses as a paren-less call.
- `try_to_call_type_with_arguments` (`src/evaluator/calls/type.yo`): a `...` or `...(e)` argument to a struct, variant or union constructor is E0012, before the count and label checks.
- `yo explain E0012` (`src/diagnostics-registry.yo`, English and Chinese).

A binder's `{ ... }`, a glob import `{ ... } :: import("m")`, `export(...(m))` and the `{ ... }` placeholder block are unchanged. That a bare `...` or `...(e)` is `unit` anywhere else is filed separately: `issues/fixed/2026-12-11-an-unresolved-operator-name-is-unit-instead-of-an-error.md`.

## Tests

- `tests/cli-cases/a-record-spread-is-e0012`: the three record-value forms are E0012 (before: two passed `check`, one was E0008).
- `tests/brace-record-dot.test.yo`, "a constructor call takes no spread (E0012)" and "a binder's `{ ... }` still binds every field".
- `tests/internal/parser.test.yo`, "Brace groups: a `...` in a record value is E0012".
- `tests/internal/diagnostics-registry.test.yo` (the entry) and `tests/internal/diagnostics-registry-examples.test.yo` (its bad example is E0012, its good example loads clean).
