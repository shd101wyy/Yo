# A type declared on demand is declared without the types it holds

**Severity:** S3 — no program is known that reaches it after the repair below; when one does, its C does not compile.

**Found:** 2027-01-01, under `issues/fixed/2027-01-01-a-program-that-spawns-a-task-and-prints-nothing-has-c-that-does-not-compile.md`.

## What happens

A C name asked for after the type declarations are written, of a type that the walk over the program did not collect, goes to `_on_demand_collect_and_declare` (`src/codegen/codegen-c.yo`). It calls `collect_named_type`, which registers the type and every type in it, and then writes the declaration of the first alone. The others are registered, so they have a name from then on, and no pass is left that would declare them:

```
error: unknown type name '__yo_t_12115896269206693146'
```

The caller that did it, the comparison in `src/codegen/yir/agree.yo`, does not ask for such a name any more where both types are one.

## Repair

Declare every type that the call registered, a type after those it holds by value. `generate_type_declarations` has the order for the types of the program (`_walk_by_value_dep`).
