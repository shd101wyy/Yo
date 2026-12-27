# Each table keyed by an instance's id holds its own copy of the id

**Severity:** S3: `yo check src/main.yo` holds about 200 MB of repeated text, 5% of its memory.

**Status:** FIXED 2026-12-27 (v0.2.96).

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

## Fix

An id is a `FuncId` (`src/func-id.yo`): one counted cell that holds the text and
its hash. The function's value and every table keyed by a function hold that
cell, so a second holder costs a pointer and a lookup does not hash the text
again. Two ids of one text are equal whichever cell holds them. The names in the
C and every output stay as they were.

`check src/main.yo` of develop 3a48530357 on Linux went from 3,894,508 to
3,020,232 kB of max RSS (-22.4%), and from 3,967.6 to 3,550.1 billion
instructions (-10.5%). The four sites above explain about 200 MB of that. The
ids had more holders, which the same census shows as other copies of long
strings: 1,345 MB in 314,653 blocks, those four sites included.

A type constructor's id stays a `String`, since types hold it by its text. So do
the C emitter's table of functions and its set of step calls: the order they are
walked in is in the C.

`tests/internal/func-id.test.yo` tests the type. The guard of the memory is
`check_src_main_max_rss_kb` in `scripts/bootstrap/memory-ratchet.tsv`.

Not done: a short id for an instance (a number, or a hash of the spelled types),
which would also make the emitted names shorter and would change every golden that
has an instance's name.
