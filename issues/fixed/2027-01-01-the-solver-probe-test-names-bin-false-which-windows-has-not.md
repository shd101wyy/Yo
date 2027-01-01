# The solver probe test names `/bin/false`, which Windows does not have

**Severity:** S3 (a compiler-internal test fails on Windows alone; the compiler is right)

## Reproducer

`yo test ./tests/internal/verifier.test.yo --parallel 1 --std-path ./std` on Windows (run 52999748175, both chips, 2026-12-31, through C and through LLVM):

```text
  ✗ probe_solver_at: a dangling path, a binary that cannot answer, one that can
    a binary that exits non-zero on --version is Unusable (at tests/internal/verifier.test.yo:468:10)
```

## Root cause

The same as on macOS (`issues/fixed/2026-12-23-the-solver-probe-test-names-bin-false-which-macos-has-not.md`): the path names no file, so the probe answers `NotFound`, which is right.

## Fix

On Windows the test takes `C:/Windows/System32/where.exe`, which answers an option it does not know with a message and exit code 2. For the next probe, a program that
does answer `--version`, it takes `C:/Windows/System32/curl.exe` in place of `/bin/echo`.

The file is its own regression test: it failed on Windows before. `backend-llvm.yml` runs `tests/internal` there (part `internal`); no other workflow does.
