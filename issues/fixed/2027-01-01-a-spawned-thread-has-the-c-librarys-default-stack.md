# A spawned thread has the C library's default stack: 128 KB on musl, 512 KB on macOS

**Severity:** S2 — a function that runs on glibc ends the program with SIGSEGV when a `Thread` runs it in a static musl build. The stack of a `Thread`, a pool worker and `spawn_blocking` depends on the C library, and no API sets it.

**Found:** 2027-01-01, for the ruling on issue #3137.

**Status:** fixed in v0.2.100.

## Reproducer

```yo
{ println } :: import("std/fmt");
{ Thread } :: import("std/thread");
depth :: (fn(n : u64) -> u64)(
  cond(
    (n == u64(0)) => u64(0),
    true => {
      r := depth(n - u64(1));
      (r ^ n) + u64(1)
    }
  )
);
main :: (fn() -> unit)({
  println(depth(u64(5000)).to_string());
  t := Thread(u64).spawn((io : Io) => depth(u64(5000)));
  println(t.join().to_string());
});
export(main);
```

| Build, no optimization | Output |
| --- | --- |
| `x86_64-unknown-linux-gnu` | `5000`, `5000` |
| `x86_64-unknown-linux-musl` | `5000`, then SIGSEGV (exit status 139) |

macOS gives a thread 512 KB (from Apple's documentation; not run).

## Cause

`__yo_raw_thread_create(t, func, arg)` is `pthread_create(t, NULL, func, arg)` (`src/codegen/types/generation.yo`): no attribute, so the platform's default. The
main wrapper asks for its size itself.

## Fix

Every thread that Yo starts asks for a stack of 2 MiB and a guard of 1 MiB below it, on Linux and macOS (`src/codegen/functions/stack-runtime.yo`,
`THREAD_STACK_SIZE`); a thread on Windows keeps the 1 MiB that the linker gives every thread there, whatever the C library. VERDICTS-142 said 8 MiB; the maintainer chose Rust's size, and a trial over the language suite, the manuals' programs and five
example projects found no program that needs more. An exhausted stack prints `stack overflow` and the thread's name before the signal ends the process.
A program that recurses deeper declares `main_stack_size :: usize(...)` in its root module and does the work in `main`.

Tests: `tests/thread-stack.test.yo`, `tests/cli-cases/stack-overflow-names-the-thread`.
