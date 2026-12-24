# Labelled constructor arguments run in field order, so one can read what a later one wrote

**Severity:** S1 — a valid program silently computes a wrong value: `P(y : q.x, x : { q.x = i32(9); q.x })` with `q.x` at 1 gives `y` 9, where the source order gives 1. Nothing is reported.

**Status:** fixed (v0.2.94). Found 2026-12-24 by the `aggregates` lane of the YIR work, by reading the emitter and running the reproducer. The coordinator reports the same result on the published v0.2.92 and on the v0.2.93 release branch. The YIR lowering (`src/evaluator/yir-build/aggregates.yo`) lowers the arguments in source order.

## Reproducer

`issues/repros/2026-12-24-labelled-constructor-arguments-run-in-field-order.yo`, whose core is:

```yo ignore
P :: struct(x : i32, y : i32);
mut(q) := P(x : i32(1), y : i32(2));
r := P(y : q.x, x : { q.x = i32(9); q.x });
p := P(y : say("struct 1", i32(1)), x : say("struct 2", i32(2)));
e := E.V(y : say("enum 1", i32(1)), x : say("enum 2", i32(2)));
```

| Part | Printed | Source order |
| --- | --- | --- |
| `r` | `x 9 y 9` | `x 9 y 1` |
| struct | `struct 2`, `struct 1` | `struct 1`, `struct 2` |
| enum variant | `enum 2`, `enum 1` | `enum 1`, `enum 2` |

Positional arguments, tuples and array literals are right: their written order is their field order.

## Root cause

The evaluator evaluates the arguments in the order written (`try_to_call_type_with_arguments`, `src/evaluator/calls/type.yo`) and records them in FIELD order (`runtime_arg_exprs_in_order(member_element_position_index) = evaluated_arg`). The C emitter generates the operands in the order of that list (`src/codegen/exprs/other-fn-call.yo`), and the statements of an operand are emitted when it is generated.

## Fix

`_constructor_field_codes` (`src/codegen/exprs/other-fn-call.yo`) generates the operands of a struct or a variant in the
order the call writes them (`_constructor_written_order`, from the call's own labels), each sequenced against the ones
written after it, and then places each code at its field. In a task `constructor_operands_as_written` gives the same order to
the walk that lays out the slots of operands held across a suspension. Test: `tests/constructor-argument-order.test.yo`.

The forms that were looked at, each run before the fix:

| Form | Before |
| --- | --- |
| struct, `Self(...)`, a generic struct, a record literal at a struct type | field order |
| a variant with labelled fields | field order |
| a `unit` field between two others | field order |
| a record literal `.{ ... }` with no struct type | as written |
| a positional argument followed by a labelled one | as written |
| labelled call arguments, `f(b : ..., a : ...)` | rejected (E0615): labels never reorder a call |
| a field default | a compile-time constant, so nothing runs |
| union | one member |
