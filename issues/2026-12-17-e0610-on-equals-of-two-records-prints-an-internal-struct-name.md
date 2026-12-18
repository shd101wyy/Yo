# E0610 for `==` on two record values prints the record's internal declaration name

**Severity:** S3 — the diagnostic names a type that no user wrote (`<struct:struct_tmp__roc_f3_main_r1c8_n0>`), so it does not say what to fix.

- Filed: 2026-12-17 from the Roc study (`plans/backlog/ROC_ADOPTION_CANDIDATES.md` §9, F3). The missing `Eq` for structural records is the gap audit's N5 (`plans/backlog/LANGUAGE_FEATURE_CANDIDATES.md` §8), which is a feature; this doc is only the name in the message.
- Status: open. Reproduced 2026-12-17 on the tree binary `yo 0.2.89` (a stage 1 of `92858b5c8`).

## Reproducer

`tmp/fixme.yo`:

```yo
{ assert } :: import("std/assert");
main :: (fn() -> unit)({
  a := .{ x : i32(1), y : i32(2) };
  b := .{ x : i32(1), y : i32(2) };
  assert(a == b, "two record values compare");
});
export(main);
```

`yo check tmp/fixme.yo --std-path ./std` (probe file `roc_f3.yo`):

```text
error[E0610]: No matching call found for operator "==" with receiver type "<struct:struct_tmp__roc_f3_main_r1c8_n0>"
  --> tmp/roc_f3.yo:5:12
  |
5 |   assert(a == b, "two record values compare");
  |            ^^
help: run `yo explain E0610` for more information
```

## Root cause

The operator refusal renders the receiver with `type_to_string` (`src/evaluator/calls/function.yo:13356`). `type_to_string_for_message` (`src/types/string.yo:548`) exists for exactly this: it prints an anonymous record by its fields (`struct(x : i32, y : i32)`) and a registered generic instance by its display name, and leaves everything else as `type_to_string` does. The operator site was not moved to it when that helper was added (`issues/fixed/2026-10-22-clone-of-an-anonymous-record-element-copies-the-element-first.md`).

## Fix direction

Use `type_to_string_for_message` at the operator site, then grep the other `type_to_string(` uses inside `format_error_message` calls under `src/evaluator/` for the same leak.

## Test

Lands with the fix: a `tests/cli-cases/` case with the program above, whose golden reads `receiver type "struct(x : i32, y : i32)"`.
