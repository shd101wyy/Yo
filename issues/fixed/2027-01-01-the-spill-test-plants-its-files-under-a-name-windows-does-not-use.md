# The spill test plants its files under a name Windows does not use

**Severity:** S3 (a compiler-internal test fails on Windows alone; the compiler is right)

## Reproducer

`yo test ./tests/internal/compile.test.yo --parallel 1 --std-path ./std` on Windows (run 52999748175, both chips, 2026-12-31, through C and through LLVM):

```text
  ✗ a compile splices only its own spill, by its byte count, and removes dead ones
```

## Root cause

A spill is named after the program, `<program>.<pid>.yo-code-spill`, and `yo compile -o fx` makes `fx.exe` on Windows. The test planted `fx.<pid>.yo-code-spill`, a name no compile uses or removes there. Compiled on Linux for a Windows target, the compiler removes `fx.exe.<dead pid>.yo-code-spill`, as it should.

## Fix

The test names the program as the platform does.

The file is its own regression test: it failed on Windows before. `backend-llvm.yml` runs `tests/internal` there (part `internal`); no other workflow does.
