# The v0.2.83 batch raises the allocation count of `check src/main.yo` by about 7%

**Severity:** S3. This is a performance regression with no wrong output. Develop's evaluator work ratchet failed at 3a218d061, so the baseline was moved under the VBD re-baseline policy (`scripts/bootstrap/memory-ratchet.tsv`, 2026-12-03 row).

## What was measured

The ratchet counts the allocation calls of `check src/main.yo` (`scripts/bootstrap/eval_work_ratchet.sh`). The table gives develop's battery counts; in each battery, both runs agree to the call.

| Head | Run | Count | Step |
| --- | --- | ---: | --- |
| 7995dd202 | 46167688047 | 5,537,718,364 | the previous baseline |
| 2e2cce287 | 46852579654 | 5,694,786,131 | +2.8% over the baseline, inside the band (green) |
| abce3de78 | 46877018751 | 5,748,810,294 | +1.0%: leaks (#2237), E-2 (#2238), E-1v (#2239), AFA-2 (#2240) |
| 3a218d061 | 46978630185 | 5,912,245,043 | +2.8%: D1 (#2241), S-0 (#2244), cg3r (#2246), the raw-pointer flowability gate (#2247), #2249 |

The batteries between these heads were superseded or cancelled, so neither step is bisected.

## Root cause

Not pinned. The evaluator-side candidates in the larger step are:
- #2241: D1's thread-reach walk, which now sees destructors and follows calls;
- #2246: cg3r's checks at run-time slots and its specialization-depth counter;
- #2247: the flowability gate, which judges the place every write lands in, at every call that can store through a `&mut` argument.

Each of these does new work per call site or per specialization. The next step is a sampling allocation profile: `alloc_sample.c` and `prof_analyze.py`, as used in #2148, on the stage-2 C of 3a218d061 against abce3de78.

## Max RSS

The same batch also crossed the max-RSS band: the battery at 1c4e3ee90 (run 47036290048) measured 2447372 kB against a 2222504 kB baseline (+10.1%; the ceiling was 2444754 kB). That row was re-baselined under the same policy. #2250's closure-capture walk is a further candidate for this part.

## Status

Open. The baseline was moved; the cost is not yet recovered.
