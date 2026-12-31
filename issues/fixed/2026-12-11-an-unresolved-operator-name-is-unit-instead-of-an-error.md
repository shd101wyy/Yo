# An unresolved operator name is `unit` instead of an error: `x := ...;` passes `check`, then `compile` is E1301

**Severity:** S2 — an invalid program is accepted by `yo check` (a bare `...`, or `...(e)`, evaluates to `unit` anywhere) and `yo compile` then fails with an internal compiler error (E1301) instead of a diagnostic at the source.

**Status:** fixed in v0.2.96. `...` is E0401 wherever it stands for a value; the placeholder block `{ ... }` still
evaluates, as `unit` (`_evaluate_begin_expression_impl` takes it). An operator that names nothing is E0401, and one on an
operand of a known type without an impl is E0610; the call stays `unit` only where the operand's type is not known yet
(a generic body's definition-time trial). The documentation's blocks are parsed and not evaluated, so none changed.
Tests: `tests/type-soundness.test.yo`, "soundness: `...` is no value".

## Reproducer

`tmp/fixme.yo`:

```yo
{ println } :: import("std/fmt");
main :: (fn() -> unit)({
  x := ...;
  (y : unit) = x;
  z := ...(i32(3));
  (w : unit) = z;
  println(i32(1));
});
export(main);
```

## Observed (seed v0.2.86, develop `bf1505a0f`)

`yo check tmp/fixme.yo` reports only the two unused-variable warnings. `yo compile tmp/fixme.yo`:

```text
error[E1301]: internal compiler error: Failed to transpile part of main's body — the emitted C for "__yo_user_main" contains an untranspiled expression, so the program would run without it
```

## Root cause

`evaluate_identifier_and_operator` (`src/evaluator/exprs/identifer-and-operator.yo`, the `.NotPending` arm) keeps a soft fallback for an operator name with no binding: "Unresolved OPERATOR names keep the soft fallback", which types the atom as `unit` with an unknown value. `...` is an operator token bound nowhere, so the atom `...` is `unit`, and `...(e)` calls it. Codegen has nothing to emit for it.

The `{ ... }` placeholder block (`_brace_group_as_block`, `src/parser.yo`) relies on this: the documentation writes `{ ... }` for a body left out, and that block evaluates the `...` atom.

## Why it was not fixed with #2401

VERDICTS-108 §2.4 scoped this hole into the record-spread PR only if no documentation block used a bare `...` as an expression. Several Yo code blocks do: `docs/en-US/ASYNC_AWAIT.md` (`cond(c1 => ..., io.await(f) => ..., true => ...)`, `match(io.await(num(io)), 42 => ..., _ => ...)`), `docs/en-US/SHARED_OWNERSHIP.md` (`impl(i32, SomeTrait(...))`), `docs/en-US/ARC.md` (a `...` statement), and their zh-CN twins. The record-value and constructor forms are E0012 since that PR (`issues/fixed/2026-12-11-a-spread-in-a-record-value-is-accepted-and-builds-a-field-named-by-it.md`).

## Fix direction

Restrict the fallback: the `...` atom is legal only as the `{ ... }` placeholder block's body (the parser can mark that node), and every other unresolved operator name is an error naming the operator. The documentation blocks above become fragments fenced `yo ignore` or are rewritten as complete programs. A test: `comptime_expect_error` over `x := ...;` and `...(i32(3))`, plus the placeholder block still evaluating.
