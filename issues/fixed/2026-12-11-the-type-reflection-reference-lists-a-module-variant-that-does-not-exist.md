# The type-reflection reference lists a `Module` variant of `TypeInfo` that does not exist

**Severity:** S3 — a documentation defect: `plans/reference/TYPE_REFLECTION.md` is the authoritative reference for `TypeInfo` and says "Status — Complete ✅", yet it declares a `Module(fields)` variant and lists it as delivered. A reader (or an agent) writing `.Module(_)` in a `match` over `TypeInfo` gets an unknown-variant error.

- Filed: 2026-12-11 (GitHub #2406 row F1, `plans/verdicts/VERDICTS-108-audit-issues-2401-2406.md` §7).
- Status: fixed in the same PR (VERDICTS-108 §7.2 rule 1: a false statement in `plans/reference/` is fixed now). No code change, so no regression test; the reference doc is the artifact.

## Reproducer

```text
$ grep -n "Module" plans/reference/TYPE_REFLECTION.md
74:  Module(
323:7. ✅ **Module/trait/dyn/sometype compound variants** — Module(fields), Trait(fields, kind), Dyn(required, negative), SomeType(name, required, negative, resolved).
```

and `TypeInfo` in `std/prelude.yo` (the enum starting `TypeInfo :: enum(`) has no `Module` variant.

## Root cause

The variant was in the first design of the enum. A module became a source-namespace struct (`is_module_type`, `src/types/guards.yo`), and `evaluate_yo_type_get_info` (`src/evaluator/builtins/type-fns.yo`) has one arm for it, the `Struct` arm, which builds `TypeInfo.Struct(fields, kind)`. The doc was never brought back to the shipped enum.

## Fix

The reference now describes the shipped enum: no `Module` and no `Slice` variant, a `Str` variant, `Some` for the unresolved bound variable, `ComptimeStr`, `comptime_str`, no `Expr`, and the guard list as the prelude has it (`is_str`; no `is_slice`, no `is_module`). A status note at the top says modules reflect as `Struct`. The same sweep found the other drifts in the same blocks (see the diff); the phase log's test list is history and is left as written.
