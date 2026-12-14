# `x86_64-pc-windows-gnu` ignores the runtime's `__declspec(thread)`, so its thread-locals are process globals

**Severity:** S2 — on the MinGW target every per-thread variable of the Windows runtime (the ready queue, the event loop's control block, the I/O port, every free list) is one variable for the whole process, so a program that runs event loops on two threads races on all of them; the MSVC target, which CI builds, is unaffected.

**Status:** OPEN. Found 2026-12-14 by lane `v0290/afa9-gen-a` while compile-checking the Windows runtime's emitted C off Windows. Compile-checked only; not run (no Windows box on the lane).

## Symptom

The emitted C of a minimal async program (`p1.yo`: one spawned `sleep`, awaited from `main`) for `--target x86_64-pc-windows-gnu`, compiled with `zig cc -target x86_64-windows-gnu -std=c11 -c` (zig 0.16.0, its MinGW headers), warns once per runtime thread-local:

```text
warning: unknown attribute 'thread' ignored [-Wunknown-attributes]
 3745 | static __declspec(thread) __yo_async_task_queue_t __yo_thread_async_queue = {NULL, NULL, 0};
```

35 such warnings for the C the released v0.2.88 compiler emits, 40 for the lane's (it adds five per-thread lists and buffers in the same spelling). Every `static __declspec(thread)` declaration in `src/codegen/async/runtime-core.yo` and `src/codegen/async/runtime-io-windows.yo` is affected. An ignored attribute leaves a plain `static`: one object shared by every thread.

## Reproducer

```sh
yo compile p1.yo --target x86_64-pc-windows-gnu --skip-c-compiler --emit-c-to p1.c --std-path ./std
ZIG_GLOBAL_CACHE_DIR=$PWD/zgc ZIG_LOCAL_CACHE_DIR=$PWD/zlc \
  zig cc -target x86_64-windows-gnu -std=c11 -c -Wno-unused-function p1.c -o p1.o 2>&1 | grep -c "unknown attribute 'thread'"
```

## Root cause

The runtime spells thread-local storage `__declspec(thread)` whenever the target is Windows (`is_target_windows`), and only MSVC-compatible front ends (`clang-cl`, clang with an MSVC triple, MSVC) honour that spelling. Clang and GCC targeting MinGW ignore it with a warning; there the spelling is C11's `_Thread_local` (or `__thread`), which the POSIX runtimes already use.

## Fix (not in this PR)

Spell the Windows runtime's thread-locals `_Thread_local` when the target's ABI is GNU (`x86_64-pc-windows-gnu`), or `_Thread_local` everywhere if every supported Windows C compiler accepts it (clang does with an MSVC triple; MSVC since VS 2019 16.8 in C11 mode). One `thread_local` spelling helper, used by every emitter that writes one. The test is an emitted-C assertion for the GNU triple in `tests/internal/uring-runtime.test.yo`.
