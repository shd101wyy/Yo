# N2 K1 and P-3's views raise the allocation count of `check src/main.yo` by 12.1%, and the steps are not attributed inside

**Severity:** S3 — a compile-time cost with no wrong output: `check src/main.yo` makes 245M more allocation calls than the 2026-12-18 baseline, and develop's evaluator work ratchet failed on every battery from `d24d007546` to the v0.2.91 cut tip.

**Found:** 2026-12-22, by the v0.2.91 coordinator, writing the cut's one re-baseline (`scripts/bootstrap/memory-ratchet.tsv`, the 2026-12-22 row). The maintainer's rule 13 for the cut forbids local ratchet runs, so every number below comes from develop's batteries.

## What was measured

Develop battery counts of `check src/main.yo` (`scripts/bootstrap/eval_work_ratchet.sh`, job "Evaluator memory ratchet (work)"; both runs agree in each), against the baseline 2,019,725,506 and its ceiling 2,120,711,781:

| Head | Run | Count | Step |
| --- | --- | ---: | --- |
| c46141f62f | 50705203202 | 2,111,380,149 | +4.5% over the baseline: N2 B1 and the v0.2.91 rows before it (green) |
| d24d007546 | 50730011316 | 2,147,278,241 | +1.70%: #2588, STD_RUST_ALIGNMENT P-3's views and lazy `split`; the first over the ceiling |
| e33331c36f | 50732560817 | 2,254,710,758 | **+5.00%: #2589, N2 K1 (an origin under an `UnsafeCell` is invariant; std's `Cell(T)` inline over it)** |
| 48eb294dd9 | 50888595153 | 2,256,496,875 | +0.08%: VERDICTS-125's L fix, A4's `Arena`, N2c C1 (#2601), the totality fix (#2602) |
| 9b0d753442 | 50896491935 | 2,264,847,443 | +0.37%: H1 (#2603), H4 (#2604), H5 (#2605) |

## What is not known

- No 2x2 (binary by tree) was taken, so each step's split is unknown. Part of it is the checker doing more work on the same source, and part is the checker's work on the new source: P-3 added std iterator source, and K1 changed `src/evaluator/calls/function.yo` (289 changed lines) and std's cells.
- No sampling allocation profile was taken.

## The optimization to look for

1. Take the 2x2 for K1 by the job's method: CI's bootstrap-stage2 C of `d24d007546` (K1's parent) and of `e33331c36f`, each rebuilt on the C library's malloc, checking each tree. If the binary part dominates, the cost is per site.
2. Profile `check src/main.yo` at `e33331c36f` the way the 2026-11-28 row did: an LD_PRELOAD backtrace every 16381st call, with the stage-2 C emitted with `--line-directives`. The candidates come from what K1 added on every call path:
   - the invariant-origin walk under a cell: `_mut_ref_under_cell_inner` and `type_holds_mut_ref_under_unsafe_cell` in `src/types/utils.yo`, which walk a type's structure with a `seen` list per question. They are a memo-by-type-identity candidate, like the 2026-11-23 `invariant_origin_names` memo.
   - the `lend_through` and argument-join changes in `src/evaluator/calls/function.yo`.
3. Fix the dominant site, and re-record the baseline at the measured count in that PR.

## Acceptance

Develop's work ratchet passes at a lower recorded baseline, with the K1 step (+107M calls) reclaimed or explained as tree cost by the 2x2.
