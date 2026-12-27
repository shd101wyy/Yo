# Each table keyed by an instance's id holds its own copy of the id

**Severity:** S3: `yo check src/main.yo` holds about 200 MB of repeated text, 5% of its memory.

## Symptom

Live heap at the peak of `check src/main.yo` by allocation site (compiler and
tree a5bc929c8a, 4,019 MB in all), the sites that copy the id of a specialized
function:

| copy | MB | blocks |
| --- | --- | --- |
| `FuncValData.func_id`, the instance's own | 104.7 | 19,466 |
| `register_specialized_base`, the key of `g_specialized_base` | 104.7 | 19,456 |
| `register_func_type` | 69.8 | 13,786 |
| `copy_func_contract_exprs` and `copy_func_signature_markers` | 30.0 | 5,308 |

An id spells the types of its instance and is 5.4 KB long on average. The first
two rows are told apart by the order of the two call sites in the function, not by
a name in the census.

## Cause

`plans/backlog/EVALUATOR_MEMORY_REDUCTION.md` §0.23 (2026-09-28) made every
registry that is keyed by a function's id share the id's handle. `String` has
become a plain value since, so what was a second handle is a copy of the text.
The comment above `copy_func_contract_exprs` in `src/evaluator/calls/helper.yo`
("The id handle is shared, not cloned") still describes the old state.

## Reproducer

Any program with many instances over long types. `check src/main.yo` is the one
measured; a small program such as `std/http/index.yo` has few instances and shows
little.

## Directions

- The id as an `Rc(String)` in `FuncValData` and in the keys of the registries.
- Or a short id for an instance: a number, or a hash of the spelled types, with
  the long spelling kept once for messages. This one also makes the emitted
  names and each lookup's hash cheaper, and it changes every golden that has an
  instance's name.
