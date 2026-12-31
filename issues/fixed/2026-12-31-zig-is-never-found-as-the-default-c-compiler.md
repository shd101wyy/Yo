# Zig is never found as the default C compiler

**Severity:** S3 (an error with a way round it, `--cc zig`)

**Status:** fixed (v0.2.99)

Without `--cc`, `yo` takes the first of `clang`, `cc`, `gcc` and `zig` on `PATH`, and the bundled toolchain when there is none
(INSTALL.md). On a machine that has only Zig it did not take it. On Linux it went on to the bundled toolchain, and fetched it
or, offline, failed:

```text
yo: error: compile: the bundled C toolchain (22.1.8-3) is not on this machine. Looked in:
```

Where no toolchain is published it says that there is no C compiler.

## Reproducer

`YO_OFFLINE=1 YO_TOOLCHAIN_DIR=/nowhere YO_CACHE_DIR=<empty> PATH=<a directory with zig, sh and ar> yo compile main.yo`

## Root cause

`_check_compiler_available` (`src/target.yo`) ran `zig --version`. Zig has no such option and exits with 1; its C compiler
is `zig cc`, which `--backend llvm` asked rightly.

## Fix

Every question goes through `src/cc-answers.yo`, which knows that `zig` is asked as `zig cc`.
