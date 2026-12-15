# `x86_64-pc-windows-gnu` ignores the runtime's `__declspec(thread)`, so its thread-locals are process globals

**Severity:** S2 — on the MinGW target every per-thread variable of the Windows runtime (the ready queue, the event loop's control block, the I/O port, every free list) is one variable for the whole process, so a program that runs event loops on two threads races on all of them; the MSVC target, which CI builds, is unaffected. AFA-9 Generation A made it worse before it was fixed: the per-thread path buffers and the pipe-read and pipe-writer free lists it introduced replace a per-call `malloc`, so on MinGW two loop threads would share (and `realloc` and free under each other) one path buffer.

**Status:** FIXED on `v0290/afa9-gen-a` (AFA-9 Generation A). Found 2026-12-14 by the same lane while compile-checking the Windows runtime's emitted C off Windows. Compile-checked only; not run (no Windows box on the lane).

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

## Fix

`_Thread_local` on every target, Windows included. Every C compiler `--cc` accepts for Windows (clang and zig with either ABI, MinGW gcc) honours it, and the Windows builds already relied on it: the state-machine pools (`src/codegen/codegen-c.yo`) and the read_dir, fs-event and poll lists of the common runtime were `_Thread_local` on every target. The `__declspec(thread)` spellings are gone from `src/codegen/async/runtime-core.yo`, `runtime-io-common.yo` (the TLS error slot), `runtime-io-windows.yo` (25 declarations), `src/codegen/functions/declarations.yo` (the thread-exit hook) and `src/codegen/functions/generation.yo` (a module-level `thread_local`), with no Windows branch left in their place.

## Tests

- `tests/internal/uring-runtime.test.yo`, "windows runtime: every thread-local is spelled _Thread_local, which the MinGW front ends honour": the core, sys, TLS, common and IOCP sections emitted for `x86_64-pc-windows-gnu` contain no `__declspec(thread)`, and the ready queue, the path buffers, the two pipe free lists and the TLS error slot are `_Thread_local`. It fails before the fix and passes after.
- The reproducer above: the lane-emitted C of `p1.yo` gives no `unknown attribute 'thread'` warning for `x86_64-windows-gnu`, and compiles for `x86_64-windows-msvc` (the triple of CI's Windows leg) with the same diagnostics as the seed-emitted C apart from those the lane's own code adds (lane record, `v90-afa9-gen-a`).
