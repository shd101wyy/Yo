# Labelled constructor arguments run in field order, so one can read what a later one wrote

**Severity:** S1 — a valid program silently computes a wrong value: `P(y : q.x, x : { q.x = i32(9); q.x })` with `q.x` at 1 gives `y` 9, where the source order gives 1. Nothing is reported.

**Status:** OPEN. Found 2026-12-24 by the `aggregates` lane of the YIR work, by reading the emitter and running the reproducer. The coordinator reports the same result on the published v0.2.92 and on the v0.2.93 release branch. The YIR lowering (`src/evaluator/yir-build/aggregates.yo`) lowers the arguments in source order.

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

Generate the operands in the written order, each settled before the next one runs, then write them into the fields. The written order is not on the constructor's record today: it is read from the call's own arguments and their labels, as `_ctor_parts` of `aggregates.yo` does.
