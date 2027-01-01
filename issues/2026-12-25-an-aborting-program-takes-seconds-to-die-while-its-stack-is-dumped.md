# An aborting program takes seconds to die while its main stack is dumped

**Severity:** S3 — on a Linux system that pipes core dumps to a handler, a `panic` or a runtime trap takes
1 s to end a program that declares a `main_stack_size` of 1 GiB, as `yo` does, and 10 s with `YO_MAIN_STACK_MB=4096`.

**Found by:** the fix for `issues/fixed/2026-12-25-the-c-int-abort-tests-time-out-writing-core-dumps.md`
(lane v94-c-int-arith).

## Reproducer

```yo
{ panic } :: import("std/assert");
main_stack_size :: usize(1073741824);
main :: (fn() -> unit)({
  panic("boom");
});
export(main);
```

## Observed

`ubuntu-24.04-arm` runner, `yo compile` with no sanitizer, two runs each, `core_pattern` piped to
`systemd-coredump`:

| `YO_MAIN_STACK_MB` | time to exit |
| --- | --- |
| 8 | 63–70 ms |
| unset (1024) | 1115–1126 ms |
| 4096 | 9970–10414 ms |

## Cause

The program body of such a program runs on a thread whose stack is mapped at its full size
(`generate_main_wrapper`, `src/codegen/functions/generation.yo`). `__yo_abort()` calls `abort()`, and the
core holds that mapping.

## Fix

Done for programs (VERDICTS-142 §A2, step MT): `main` runs on the process's main thread, whose mapping is as large as what it used. What is left is a root that
declares a large `main_stack_size`, as the compiler's does. For that one: leaving the unused part of the stack out of the core (`madvise(MADV_DONTDUMP)`) keeps a
usable backtrace only if the used part stays in it.
