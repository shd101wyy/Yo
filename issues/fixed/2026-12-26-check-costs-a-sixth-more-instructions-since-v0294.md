# `yo check` costs a sixth more instructions since v0.2.94

**Severity:** S3: a cost, no wrong answer.

**Fixed:** 2026-12-26, v0.2.95.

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

In v0.2.95, arrow-parameters and negative-impl-order add 1.25 G together, where `060bf425ae` took about 0.8 off. Nearly all of it is one
thing: while any negative impl was pending, each trait check named the trait through the environment before it asked whether the type has a
pending negative impl at all. receiver-by-value, bound-value-parameter, constant-address-store, member-binder-shadow and recur-origin-wall
are within 0.3 G together. `bump_type_key_epoch` at a registration does not show in the profile.

The double evaluation of an operator's right operand
([its issue](2026-12-26-the-right-operand-of-an-overloaded-operator-is-evaluated-twice.md)) is older than v0.2.93: 1.8 G of 73.4 there and
2.2 G of 85.4 with #2723, so 0.4 G of the 12.

## Fix

| Tree | `check ./std/collections` | empty module |
| --- | --- | --- |
| v0.2.93 | 73.44 | 14.39 |
| v0.2.94 | 84.84 | 16.01 |
| v0.2.95 before (`29de3691a3`) | 86.63 | 16.33 |
| v0.2.95 with the fixes | 71.94 | 14.14 |

1. A function default is checked a second time only when its body can call a member on a value (`_may_call_member_of_value`,
   `src/evaluator/types/trait.yo`). About 5.7 G.
2. `str`'s substring search compares the first byte before it calls `memcmp`. `_classify_message` searches each error text, also the ones a
   trial drops, for some 35 phrases. About 4 G; this cost is older than v0.2.93.
3. A trait check asks for a pending negative impl of the type before it names the trait. About 1 G.
4. An operator's right operand is evaluated once when it has the parameter's type. The rest.

## What stays

Without the second fix, which is not about v0.2.94, the total would be about 2.4 G (3%) above v0.2.93. That is the price of a right answer: the memo keeps an instance
of its own for each type variable, so that a method's receiver typed by a type parameter resolves through that parameter, and more
instances are specialized.
