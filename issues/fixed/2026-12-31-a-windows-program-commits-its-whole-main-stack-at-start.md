# A Yo program on Windows commits its whole main stack, 1 GiB, when it starts

**Severity:** S2

**Found:** by `scripts/peak-memory.py` in the job `memory` of `backend-llvm.yml` (run 52963258646): `yo` alone had 11.4 to 12.5 GB committed
on Windows, with `YO_MAIN_STACK_MB=4096`, where the same work has a peak of about 6.3 GB resident on Linux.

**Fixed in v0.2.99.**

## Root cause

`main` starts the program on a thread with a stack of 1 GiB (`src/codegen/functions/generation.yo`):

```c
CreateThread(NULL, (SIZE_T)__yo_main_stack, __yo_main_thread_entry, NULL, 0, NULL);
```

The comment beside it said that Windows reserves the address space and commits lazily. It does so with the flag
`STACK_SIZE_PARAM_IS_A_RESERVATION` alone. Without it `dwStackSize` is the size to *commit* (Microsoft, "CreateThread", `dwCreationFlags`).

A committed page counts against the limit of the machine, its memory and its page file, before anything touches it. So eight small Yo
programs at once asked for 8 GiB. When the limit is reached, `CreateThread` fails, and `main` then runs the program on the first thread, whose
stack is 1 MiB: a deep recursion that fits elsewhere ends in a stack overflow.

Both backends have it, since `main` is C in both.

## Fix

The flag. MinGW's headers have it too.

## Test

`tests/cli-cases/compile-a-windows-program-reserves-its-stack` reads the flag in the C for `x86_64-pc-windows-msvc`. The job `memory` shows the
effect.
