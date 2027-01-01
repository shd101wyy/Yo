# The tests of `find_yo_version_file` compare paths as texts

**Severity:** S3 (a compiler-internal test fails on Windows alone; the compiler is right)

## Reproducer

`yo test ./tests/internal/version.test.yo --parallel 1 --std-path ./std` on Windows (run 52999748175, both chips, 2026-12-31, through C and through LLVM):

```text
  ✗ find_yo_version_file: finds .yo-version in current directory
    must find the file in the start dir (at tests/internal/version.test.yo:173:17)
  ✗ find_yo_version_file: finds .yo-version in parent directory
  ✗ find_yo_version_file: picks nearest .yo-version in directory hierarchy
```

## Root cause

The expected path came from `path_join`, which writes `\` on Windows, and the found one from `Path.to_string()`, which writes `/`. They are the same path.

## Fix

The test compares two `Path` values.

The file is its own regression test: it failed on Windows before. `backend-llvm.yml` runs `tests/internal` there (part `internal`); no other workflow does.
