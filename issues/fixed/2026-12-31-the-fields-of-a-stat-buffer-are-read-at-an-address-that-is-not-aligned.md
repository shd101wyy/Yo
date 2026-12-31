# The fields of a stat buffer are read at an address that is not aligned

**Severity:** S3: undefined behaviour in C that no target of ours shows.

**Found:** 2026-12-31, by the language suite under the undefined-behaviour sanitizer with the C printed from the lowered bodies
(`tests/sys/time.test.yo`, `tests/sys/umask.test.yo`). **Status:** fixed (v0.2.98).

```
runtime error: member access within misaligned address 0x7f879fbfc0cc for type 'struct statx', which requires 8 byte alignment
```

## Root cause

`__yo_statx_size` and its siblings take a `*u8`, a buffer of bytes. An `Array(u8, usize(256))` is such a buffer and has the alignment 1. The run time
read it as a `struct statx`, which has the alignment 8. The tree emitter gave each local a variable of its own, and clang puts a large array at
a multiple of 16, so the sanitizer had nothing to report.

## Fix

The accessors read through a view of the struct with the alignment 1, on Linux, macOS and wasm.
