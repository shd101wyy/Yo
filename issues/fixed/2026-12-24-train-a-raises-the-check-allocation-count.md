# Train A of v0.2.94 raises the allocation count of `check src/main.yo` by 7.7%

**Severity:** S3 (compile time)
**Status:** fixed

Found 2026-12-24 by the develop battery at 0edae20ab7 (run 51596248494, "Evaluator memory ratchet (work)"):

```text
FAIL: evaluator work regression — 2371506031 allocation calls > 2312423912 (baseline 2202308488 + 5%).
```

The battery before it, at 04dcaca5be, counted 2190285907, so the step is +8.3%. #2723 (dbdf5e259b), nineteen evaluator and codegen fixes in one squash,
is the only change of `src/` or `std/` between the two. The same battery measured the 8 GB build's peak at 6573832 kB,
+1.6% over 04dcaca5be.

The baselines were moved so that a later regression shows (`scripts/bootstrap/memory-ratchet.tsv`). What is missing is
the attribution: which of the nineteen fixes allocates, and whether the work is needed.

## Attribution (2026-12-25)

Both stage-2 compilers rebuilt on the C library's malloc on one box, each over the same source trees. The counter is a
sampling one (a stack every 1999th or 9973rd call); its total is exact:

| Compiler | Tree 04dcaca5be (before) | Tree 0edae20ab7 (after) |
| --- | --- | --- |
| 04dcaca5be (before #2723) | 2190285907 (CI's count) | 2217712739 |
| 0edae20ab7 (with #2723) | 2351033059 | 2375867251 |
| with this fix | not measured | 2242127728 |

The compiler does more work: 2217712739 calls before and 2375867251 after over the same tree, +7.1%. The tree it
checks grew too: 2351033059 to 2375867251 with one compiler, +1.1%.

Two of the nineteen fixes own 135.9M of the 158.2M calls that the new compiler adds over one tree:

| Site | Calls | Fix |
| --- | --- | --- |
| `_field_type_at_instance`, called for every field of a struct by `field_types_at_instance` (a destructuring) | 72.0M | a field of a generic instance holds what that instance's argument holds |
| `_ctfe_type_variables_differ` (the memo of compile-time calls) | 64.0M | a receiver typed by a type parameter calls the parameter's own method |

- `field_types_at_instance` asked for each field by the text of its index, and each question scanned the fields from the
  first, making the text of every index it passed. A module is a struct of all its members, so each
  `{ a, b } :: import(...)` cost the square of the module's size.
- `_ctfe_type_variables_differ` walked both type arguments for each memo entry that a lookup compares. The other two
  facts of a type argument are remembered per type-shape epoch (`CtfeArgFacts`), and the first comparison with an entry
  reads none of them; this test was outside both.

The rest is about 1% of the count, spread: no other function that #2723 adds makes more than 5M calls.

## Fix

`field_types_at_instance` makes the instance's origin map once and maps each field in one pass. `CtfeArgFacts` holds the
ids of a type argument's abstract variables in place of the bit "has one": two lists that differ cover the old test (only
one side has any) and the new one, so one test replaces two. No judgement is meant to change. Over the same tree the count is
2242127728. On develop 947d19dbdb the ratchet goes from 2598502264 to 2434772037 (-6.3%).
