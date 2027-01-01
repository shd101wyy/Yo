# The std image test puts the heap at a 16 KB page on Windows

**Severity:** S3 (a compiler-internal test fails on Windows alone; the compiler is right)

## Reproducer

`yo test ./tests/internal/std-image.test.yo --parallel 1 --std-path ./std` on Windows (run 52999748175, both chips, 2026-12-31, through C and through LLVM):

```text
  ✗ std image: a word that moved with the executable is recorded
    requires failed: self.is_ok() (at tests/internal/std-image.test.yo:112:12)
  (and five more tests of the file)
```

## Root cause

The heap of an image starts at the first page of the target: 16,384 bytes hold for Linux and macOS, and Windows maps views at 65,536. The images the test writes by hand had it at 16,384 on every platform, so the reader refused them on Windows.

## Fix

`_HEAP` in the test is 65,536 on Windows.

The file is its own regression test: it failed on Windows before. `backend-llvm.yml` runs `tests/internal` there (part `internal`); no other workflow does.
