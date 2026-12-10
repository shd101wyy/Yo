# RV-6's three network verify cli-cases fail under `--network`: their HOME goldens omit the downloaded Z3

**Severity:** S3

**Found:** 2026-12-10, while gating VCACHE-1/2 (branch `v0287/vcache`).

## Reproducer

```bash
YO_SELF_BIN=<a stage-1 of develop 9349c6159 or later> \
  scripts/cli-diff-test.sh --network verify-strict-all-vacuous verify-no-function-to-verify verify-runtime-mode-covers-nothing
```

## Observed

Every case is a GOLDEN-DIFF on its HOME tree, with develop's own binary:

```text
── GOLDEN-DIFF  verify-strict-all-vacuous  (rc=1; home)
    only-in-self:   ./.cache/yo/solvers/z3-5.1.0-x86_64-unknown-linux-musl/LICENSE.txt
    only-in-self:   ./.cache/yo/solvers/z3-5.1.0-x86_64-unknown-linux-musl/bin/z3
```

## Root cause

The cases are `network=1`: the sandbox HOME has no cached Z3, so `yo verify` downloads the pinned one into `~/.cache/yo/solvers/`. The goldens were recorded on a machine where the solver was found without a download, so the recorded HOME tree lacks it. CI runs the cli-cases without `--network`, so the cases are skipped there and the defect went unseen.

## Fix

Each case gets an `ignore` file with `./.cache/yo/solvers/*`: the downloaded solver is environment, not output. The HOME goldens were re-recorded in the VCACHE PR, where the verify cache also moves out of HOME into the project's `yo-out/verify-cache/`. The three cases pass under `--network` three runs in a row.
