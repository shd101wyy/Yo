# The FV harness step asserts RV-6's exit-code rule on the seed, which predates it

**Severity:** S3 — develop's "Formal verification (pinned Z3, harness)" job fails on every push until the seed carries RV-6 (CI only)

**Found:** 2026-12-10, develop's `test.yml` battery at `7d93bd037` (run 48458761476), job "Formal verification (pinned Z3, harness)".

## Reproducer

The step "yo verify harness report (JSON)" runs `yo verify ./std/spec --format json` and asserts that the exit code is 1 when the report covers no function (std/spec declares no `verify` function). `yo` on that runner is the seed (`SEED_VERSION` v0.2.86), which predates RV-6 (#2387) and exits 0:

```text
{"solver":"/usr/local/bin/z3","z3_pin":"5.1.0","mode":"verify","harness_ok":true,...,"summary":{"total":0,...}}
AssertionError: yo verify ./std/spec exited 0 with 0 function(s) covered (expected 1)
```

Locally: the v0.2.86 seed exits 0 over `./std/spec`; a stage 1 built from `9349c6159` (RV-6) exits 1 with `yo: error: verify: no function was verified at ./std/spec: no function in the 2 .yo file(s) carries a verify or verify+ pragma`.

## Root cause

RV-6 rewrote the step's expectation to the tree's new rule but left the step on the seed. The job's other `yo verify` steps stay on the seed by design (their inputs cover functions, so the rule does not decide them); this one asserts the rule itself.

## Fix

The step runs `/tmp/yo-stage1 verify` (the job already installs stage 1 for its `yo test` steps, and `YO_STD` points it at the tree's std). The step's own assertion is the check: it passes on the stage 1 (`verify harness: ok (0 function(s) covered, rc 1)`).
