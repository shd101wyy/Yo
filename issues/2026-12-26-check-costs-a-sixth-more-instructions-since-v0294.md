# `yo check` costs a sixth more instructions since v0.2.94

**Severity:** S3: a cost, no wrong answer.

**Status:** open

Found 2026-12-26 by the coordinator of v0.2.95, comparing releases; attributed by lane check-cost.

## Measurement

`check ./std/collections` over one fixed tree (std of `236fff31d4`), user instructions (`perf_event_open`, `instructions:u`), linux-x86_64, `-O2`, mimalloc. Every run passes 11 files of 11.

| Compiler | G instructions |
| --- | --- |
| v0.2.93 (`04dcaca5be`) | 73.44 |
| `0edae20ab7`: v0.2.93 and #2723 only | 85.42 |
| `95a2c35490` | 85.89 |
| `6feddb7d51` | 85.90 |
| `ca5ff5db39` | 85.99 |
| v0.2.94 (`7c281c71f9`) | 84.84 |
| v0.2.95, `join1` | 85.57 |
| `join1` and receiver-by-value (`6cad581f2e`, with `060bf425ae`) | 85.43 |
| the same and bound-value-parameter (`b876d349ef`) | 85.38 |
| the same, arrow-parameters and negative-impl-order (`236fff31d4`) | 86.63 |

An empty module, which is the cost of the prelude, went from 14.39 to 16.01 with #2723 and to 16.33 in `236fff31d4`.

## Attribution

All of the rise in v0.2.94 is #2723. By sampled profile, of its 12.0 G:

- 5.8 G: `_check_defaults_as_bounded` (`src/evaluator/types/trait.yo`) evaluates every function default of a trait a second time, for each instance of a parameterized trait (`Eq(Rhs)`, `Ord(Rhs)`, `Index(Idx)`). It exists to record which trait supplies a member called on a value of type `Self`. The defaults of these traits call no member on a value, so there is nothing to record.
- 1.0 G: the memo's comparison walked the type variables of both sides (fixed by `060bf425ae`).
- The rest is spread over specializations, struct and enum types and where clauses. The memo keeps an instance of its own for each type variable since "a receiver typed by a type parameter" was fixed, so more instances are made: `evaluate_enum_type` runs 833 times and not 504, `create_specialized_function_inline` 4954 and not 4338.

In v0.2.95, negative-impl-order adds 1.25 G. While any negative impl is pending, each trait check names the trait through the environment before it asks whether the type has a pending negative impl at all.
