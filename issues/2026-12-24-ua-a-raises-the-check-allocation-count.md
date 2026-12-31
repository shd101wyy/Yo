# UA-A raises the evaluator's allocation count by 4%

**Severity:** S3 — a slower `yo check`, no wrong result

**Status: OPEN.** Found 2026-12-24 by the develop battery's "Evaluator memory ratchet (work)" job.

## Measurement

Allocation calls of `check src/main.yo`, counted by the job, two runs agreeing to the call each time:

| develop at | run | calls |
| --- | --- | --- |
| 54e6b7555f | 51372896147 | 2107578236 |
| b8d6b1d679 (#2714) | 51412917341 | 2115756242 |
| d0efeab0b1 (#2716) | 51419687143 | 2118210551 |
| c9c008fe28 (#2717, UA-A) | 51452351260 | 2202308488 |

The step of UA-A is +84.1M calls, +4.0%. With the +4.0% that earlier commits had gathered since ba9984c5e2 it passed the 5% tolerance. The row in `scripts/bootstrap/memory-ratchet.tsv` was re-recorded for the v0.2.93 cut.

## What is not known

UA-A adds a rule to the evaluator (E1001 to E1003, a call's signature read for raw pointers) and also rewrites raw operations in `src/` and `std/`, so the tree that is checked grew as well. The two were not separated.

## Next step

A 2x2 by the job's method: the compilers of d0efeab0b1 and c9c008fe28, each on both trees. If the compiler's part is the larger one, take a sampling allocation profile of `check src/main.yo` and look for a copy per call in the raw-operation check.
