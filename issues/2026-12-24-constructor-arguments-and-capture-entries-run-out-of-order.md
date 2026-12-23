# Labelled constructor arguments run in field order, and capture-list entries in hash order

**Severity:** S2 — a valid program computes a wrong value: `P(y : q.x, x : { q.x = i32(9); q.x })` gives `y` the value `q.x` has after the later argument wrote it. Nothing is reported.

**Status:** OPEN. Found 2026-12-24 by the `aggregates` lane of the YIR work, by reading the emitter and running the reproducer. The YIR lowering (`src/evaluator/yir-build/aggregates.yo`) already evaluates both in the order written.

## Reproducer

`issues/repros/2026-12-24-constructor-arguments-and-capture-entries-run-out-of-order.yo`, compiled with a build of the v0.2.93 tree (`yo compile <file> --std-path std --cc gcc`):

```yo ignore
p := P(y : say("struct 1", i32(1)), x : say("struct 2", i32(2)));
r := P(y : q.x, x : { q.x = i32(9); q.x });
c := ({ b : say("capture 1", i32(1)), a : say("capture 2", i32(2)), zz : say("capture 3", i32(3)), k : say("capture 4", i32(4)) }(n) => (n + a + b + zz + k));
```

What it prints, and what the source order gives (`P :: struct(x : i32, y : i32)`, `q.x` is 1 before the call):

| Part | Printed | Source order |
| --- | --- | --- |
| struct | `struct 2`, `struct 1` | `struct 1`, `struct 2` |
| enum variant | `enum 2`, `enum 1` | `enum 1`, `enum 2` |
| `r.x r.y` | `9 9` | `9 1` |
| capture list | 1, 2, 4, 3 | 1, 2, 3, 4 |

Positional arguments, tuples and array literals are right: their written order is their field order.

## Root cause

- Constructors: the evaluator evaluates the arguments in the order written (`try_to_call_type_with_arguments`, `src/evaluator/calls/type.yo`) and records them in FIELD order (`runtime_arg_exprs_in_order(member_element_position_index) = evaluated_arg`). The C emitter generates the operands in the order of that list (`src/codegen/exprs/other-fn-call.yo`), and each operand's statements are emitted when it is generated.
- Capture lists: `create_capture_type_and_value` (`src/evaluator/utils/closure.yo`) builds the record's fields from the keys of a `HashMap`, and `generate_closure_construction` (`src/codegen/exprs/closures.yo`) generates each entry's initializer while it walks the FIELDS. `expr_info_capture_field_inits` holds the entries in the order written, and is only searched by label.

## Fix

Generate the operands in the written order, each settled before the next one runs, then write them into the fields. The order of a constructor's arguments is not on its record today: it is read from the call's own arguments and their labels, as `_ctor_parts` of `aggregates.yo` does.
