# Train A of v0.2.94 raises the allocation count of `check src/main.yo` by 7.7%

**Severity:** S3 (compile time)
**Status:** open

Found 2026-12-24 by the develop battery at 0edae20ab7 (run 51596248494, "Evaluator memory ratchet (work)"):

```text
FAIL: evaluator work regression — 2371506031 allocation calls > 2312423912 (baseline 2202308488 + 5%).
```

The battery before it, at 04dcaca5be, counted 2190285907, so the step is +8.3%. #2723 (dbdf5e259b), nineteen evaluator and codegen fixes in one squash,
is the only change of `src/` or `std/` between the two. The same battery measured the 8 GB build's peak at 6573832 kB,
+1.6% over 04dcaca5be.

The baselines were moved so that a later regression shows (`scripts/bootstrap/memory-ratchet.tsv`). What is missing is
the attribution: which of the nineteen fixes allocates, and whether the work is needed.

## To do

Compare the allocation sites of the two batteries' own stage-2 compilers over one source tree
(`scripts/bootstrap/alloc_site_report.py`). Checking the same tree with both separates "the compiler does more work"
from "the tree it checks grew". Then remove what is not needed and lower the baseline.
