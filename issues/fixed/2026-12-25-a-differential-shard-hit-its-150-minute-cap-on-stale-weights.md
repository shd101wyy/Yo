# A differential shard hit its 150-minute cap because the weight table was stale

**Severity:** S2 (CI infrastructure): no compiler defect, but the lost shard fails `merge-gate`, and a release needs that gate green on the exact tip of develop.

**Status:** fixed 2026-12-25 by re-measuring `scripts/bootstrap/differential-shard-weights.tsv`.

## What happened

`Compiler internal tests (tests/internal, self-hosted differential shard 8)` of develop run 51766565649 (ca5ff5db39, job 160060472013) ended with:

```
The job has exceeded the maximum execution time of 2h30m0s
```

Every test that ran had passed. The job was cut off in its last file, `yir-build-spine.test.yo`, with 15 of 18 tests done. The other 11 shards took 45 to 100 minutes.

## Root cause

`scripts/bootstrap/differential_shard.sh` places files by the minutes in the weight table, and the table no longer matched the tests. It predicted 76 minutes for every shard. In shard 8:

| File | Table | Measured |
| --- | --- | --- |
| `verifier-ghost.test.yo` | 13.1 | 55.4 |
| `verifier-refine.test.yo` | 13.5 | 19.0 |
| `verifier-spec-refine.test.yo` | 11.5 | 15.3 |
| `yir-build-spine.test.yo` | none, so the default of 10 | 41.8 when it was cut off |

The runner was also slow: the first three files took 21% to 38% longer than on run 51581939332.

## Fix

Every row is measured again, as the slower of runs 51581939332 and 51766565649. Files that had no row have one, and the row of a deleted file is gone.

The tier now takes about 1,030 minutes in all. When a shard passes about 110 minutes again, raise the shard count, not the cap (the comment on the job in `test.yml`).
