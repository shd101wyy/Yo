# `version-install-pinned` matches every `0.2.1` in the transcript, so its golden drifts

**Severity:** S3: a test-harness defect, not a compiler bug. This is a `--network` cli-case, so CI never runs it. Locally it reports a GOLDEN-DIFF on every tree, the v0.2.86 seed included, so a real regression in `yo version install|list|clean` would be hidden in the noise.

Found 2026-12-11 by lane v88-sf, in a full `scripts/cli-diff-test.sh --network` run.

## Reproducer

```text
$ YO_SELF_BIN=$(which yo) bash scripts/cli-diff-test.sh --network version-install-pinned   # the v0.2.86 seed
── GOLDEN-DIFF  version-install-pinned  (rc=0; stdout)
    stdout diff (golden < / run >):
      11a12,17
      > 0.2.1
      > 0.2.1
      > 0.2.1
      > 0.2.1
      > 0.2.1
      > 0.2.1
```

The tree's stage 1 gives the same diff. A `--record` run once wrote `expected_rc` 1 and three lines instead of seventeen. That is GitHub refusing a download mid-run.

## Root cause

The case kept `stdout_keep_match=0\.2\.1`, applied with `grep -oE`. That prints one line per `0.2.1` substring anywhere in the transcript, so the golden counts substrings in text that is not stable:

- `Downloading Yo v0.2.1 (yo-v0.2.1-<triple>)`: two.
- Each bundle-name retry (`No yo-v0.2.1-… on v0.2.1 — retrying …`): three. The number of retries depends on the platform and on what the release carries.
- `Installed Yo v0.2.1 to <home>/.cache/yo/versions/0.2.1`: two since the install path was printed, one before.
- `No Z3 solver installed for Yo v0.2.1: HTTP 404 fetching …/v0.2.1/yo-v0.2.1-…-z3.tar.gz`: three. This line is new since solver distribution (SD), and v0.2.1 has no solver bundle.
- An HTTP retry (PACKAGE_SOURCES stage 1, "one retry") or a rate-limited request adds lines or ends the run.

The golden was recorded before the install path and the solver fetch were printed. It is stale on every platform, and a re-record is only as good as that run's network luck.

## Fix

`stdout_keep_match` keeps three substrings, one per command: `Installed Yo v0.2.1`, the `  0.2.1` row of `yo version list`, and `Removed cached Yo v0.2.1`. None of them depends on the platform, the bundle name, the retries, the install path or the solver.

## Fixed

Fixed 2026-12-11 on branch `v0288/sf` (DEFAULT_ON_VERIFICATION SF): `tests/cli-cases/version-install-pinned/opts` and its re-recorded `expected_stdout`. The case passes with the tree's stage 1 and with the v0.2.86 seed, both under `--network`.
