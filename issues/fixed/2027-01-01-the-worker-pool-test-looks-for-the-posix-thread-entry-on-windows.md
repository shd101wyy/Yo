# The worker pool test looks for the POSIX thread entry on Windows

**Severity:** S3 (a compiler-internal test fails on Windows alone; the compiler is right)

## Reproducer

`yo test ./tests/internal/gc-runtime-atomics.test.yo --parallel 1 --std-path ./std` on Windows (run 52999748175, both chips, 2026-12-31, through C and through LLVM):

```text
  ✗ the worker pool: a worker takes its pinned queue first, and a pool shut down from its own worker is not joined there
    codegen pin marker not found in emitted C: static void* __yo_worker_thread_entry(void* arg) {
```

## Root cause

The test reads the runtime that is printed for the host. For Windows the entry of a thread is a function for `_beginthreadex`, `static unsigned __stdcall __yo_worker_thread_entry(void* arg)`.

## Fix

The test looks for the entry of its platform. The body it then reads is the same text.

The file is its own regression test: it failed on Windows before. `backend-llvm.yml` runs `tests/internal` there (part `internal`); no other workflow does.
