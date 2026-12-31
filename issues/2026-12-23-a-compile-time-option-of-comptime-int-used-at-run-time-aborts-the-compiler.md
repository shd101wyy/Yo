# A compile-time `Option(comptime_int)` used in run-time code aborts the compiler

**Severity:** S2 — the compiler aborts with an internal message instead of a diagnostic; no wrong code is emitted.

- Filed: 2026-12-23 (lane `v93-comptime-slots`, a probe of the slots a compile-time integer can reach). Seen on develop's stage 1 `typed-literal-refs` of 2026-12-23.
- Status: open.

## Symptom

The reproducer is [`issues/repros/2026-12-23-a-compile-time-option-of-comptime-int-used-at-run-time-aborts-the-compiler.yo`](repros/2026-12-23-a-compile-time-option-of-comptime-int-used-at-run-time-aborts-the-compiler.yo): `O :: Option(comptime_int).Some(3)` matched in `main`. `(y : Option(u8)) = O` in the same place aborts the same way.

```text
get_enum_variant_c_name: no C type name found for enum Option(comptime_int)
get_enum_variant_c_name: enum type not registered (see stderr) (at src/codegen/utils/index.yo:2331:7)
```

## Root cause

`Option(comptime_int)` has no C type, and codegen renders the constant at its own type (`generate_comptime_value`, `src/codegen/exprs/comptime-value.yo`). The evaluator does not reject the run-time use, and a typed `Option(u8)` slot accepts the constant.

## Fix shape

An array constant has the rule since 2026-12-23 (`adopt_comptime_slot_type`, `src/evaluator/values/integer.yo`): a typed slot retypes and checks it. An enum constant needs either the same (its payloads checked at the slot's payload types) or an E0601 at the slot; a run-time use with no typed slot needs a diagnostic that names the `comptime_int` payload.

## Test

The reproducer and the `Option(u8)` slot, `O` holding 3 and 300.
