# The hollow sweep scores a test file whose every test a pragma skips as RED

**Severity:** S3 — develop's battery goes red on a file that is skipped by design (CI only; no user-visible behaviour)

**Found:** 2026-12-10, develop's `test.yml` battery at `7d93bd037` (run 48458761476), job "Full-corpus hollow sweep (language files, self-hosted, stripe 1/2)".

## Reproducer

The sweep runs each language test file on its own with `YO_TEST_LEAK_VERDICT=0`. `tests/async/exit-release.test.yo` carries `pragma(Pragma.NeedsLeakVerdict)`, so the runner skips it, and since RV-6 (#2387) a `yo test` run that ran no test exits 1:

```sh
YO_TEST_LEAK_VERDICT=0 yo test tests/async/exit-release.test.yo --parallel 1; echo rc=$?
```

```text
yo: error: test: no test ran: all 1 test file(s) were skipped by pragma(Pragma.SkipWasm*), pragma(Pragma.SkipWindows) or pragma(Pragma.NeedsLeakVerdict) on this target
Skipping 1 test file(s) with pragma(Pragma.NeedsLeakVerdict): the leak verdict is off (YO_TEST_LEAK_VERDICT=0), so these tests would pass vacuously
rc=1
```

The sweep's scorecard:

```text
FAIL: failing file(s) not in scripts/bootstrap/known-failing.tsv — a NEW regression under the self-hosted compiler.
      (HOLLOW = reports passes while running nothing; RED = non-zero exit/timeout)
  tests/async/exit-release.test.yo	RED
```

## Root cause

`scripts/bootstrap/hollow_sweep69.sh` scored every non-zero exit as RED. Before RV-6 the all-skipped run exited 0 and scored `GREEN_NOBATCH`; RV-6 made it an error (correctly: a run that covered nothing is not green), and the sweep is a caller that can legitimately select a file that runs nothing (`testing.instructions.md`: "A CI step that can legitimately select nothing must test for that itself").

## Fix

The sweep scores a file `SKIPPED` when no batch C was compiled and the log carries the runner's `no test ran: all N test file(s) were skipped by pragma` error. `SKIPPED` is not gated (only `HOLLOW` and `RED` are). Any other non-zero exit stays RED. Checked by the sweep itself: run on `tests/async/exit-release.test.yo` with the RV-6 stage 1 it scores `SKIPPED rc=1 hollow=NA` and the gate prints `SWEEP_GATE_OK`.
