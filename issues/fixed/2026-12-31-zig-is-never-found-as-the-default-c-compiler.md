# Zig is never found as the default C compiler

**Severity:** S3 (an error with a way round it, `--cc zig`)

**Status:** fixed (v0.2.99)

Without `--cc`, `yo` takes the first of `clang`, `cc`, `gcc` and `zig` on `PATH` (INSTALL.md). On a machine that has only Zig
it took none:

```text
Error: No C compiler found. Please install a C compiler (cc, gcc, clang, or zig) or specify one using the -cc/--c-compiler flag.
```

## Reproducer

`PATH=<a directory with zig alone> yo compile main.yo`

## Root cause

`_check_compiler_available` (`src/target.yo`) ran `zig --version`. Zig has no such option and exits with 1; its C compiler
is `zig cc`, which `--backend llvm` asked rightly.

## Fix

Every question goes through `src/cc-answers.yo`, which knows that `zig` is asked as `zig cc`.
