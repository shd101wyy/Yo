# The solver probe test names `/bin/false`, which macOS does not have

**Severity:** S3 (one compiler-internal test fails on macOS; no user sees it, and CI runs the file on Linux only)

## Reproducer

`yo test tests/internal/verifier.test.yo --parallel 1 --std-path ./std` on macOS 26 (arm64), 2026-12-23:

```text
  ✗ probe_solver_at: a dangling path, a binary that cannot answer, one that can
    Test failed with exit code 6
41 passed
1 failed
```

## Root cause

The test asserts that a binary that exits non-zero on `--version` is
`SolverProbe.Unusable`, with `/bin/false` as the binary. macOS has
`/usr/bin/false` and no `/bin/false`, so the probe answers `NotFound`, which is
right for a path that names no file. The probe is correct; the test is not.

## Fix

The test takes the path of the platform it runs on. It is its own regression
test: it failed on macOS before.
