# The tests of the LLVM printer use what the C library of Windows does not have

**Severity:** S3 (a compiler-internal test fails on Windows alone; the compiler is right)

## Reproducer

`yo test ./tests/internal/llvm-text-clang.test.yo --parallel 1 --std-path ./std` on Windows (run 52999748175, both chips, 2026-12-31, through C and through LLVM):

```text
  ✗ llvm text: clang compiles the program, links it with C and it gives C's answers
    tests/llvm/program.c:104:12: error: use of undeclared identifier 'SIGTRAP'
  ✗ llvm body: clang compiles the bodies and each operator gives the answer written for it
    lld-link: error: could not open 'm.lib': no such file or directory
  ✗ llvm values: the functions of values.yo and calls.yo give the C backend's answers
    lld-link: error: could not open 'm.lib': no such file or directory
```

## Root cause

Four things of these files (`llvm-body-clang.test.yo` and `llvm-values-clang.test.yo` beside the one above) hold for Linux and macOS alone:

- `-lm`: the functions of C's mathematics are in the C library itself on Windows, and there is no `m.lib`.
- `SIGTRAP`: Windows' C library has no such signal; a trap is an exception there.
- The end of a line: `printf` writes `\r\n` on Windows, and the answers were compared with texts that end in `\n`.
- `labs`, which `tests/llvm/calls.yo` declares with `i64`: a C `long` has 32 bits on Windows, so its answer would be wrong for a value outside them.

## Fix

`with_libm` in `tests/llvm/clangs.yo` gives `-lm` outside Windows. `tests/llvm/program.c` catches the exception with `SetUnhandledExceptionFilter` there. `calls.yo` calls `llabs`. `printed` takes the line
ends of Windows out of an answer.

The file is its own regression test: it failed on Windows before. `backend-llvm.yml` runs `tests/internal` there (part `internal`); no other workflow does.
