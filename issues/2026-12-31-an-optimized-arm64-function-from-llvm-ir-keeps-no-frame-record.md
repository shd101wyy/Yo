# On Linux and macOS arm64 an optimized function printed as LLVM IR keeps no frame record, and the same function through C does

**Severity:** S3

**Found:** 2026-12-31, by comparing the attributes of clang's IR of small C twins with the printer's (LLVM_BACKEND §3.4).

clang writes `"frame-pointer"="non-leaf"` on each C function for `aarch64-unknown-linux-gnu` and `aarch64-apple-darwin` (clang 18
to 21; `"non-leaf-no-reserve"` since 22). The LLVM printer writes no such attribute, and LLVM then sets up no frame record. On
Linux it also uses the frame pointer `x29` as an ordinary register.

## Reproducer

26 values that live across calls (`define i64 @f(ptr %p) nounwind { %a0 = call i64 @g(i64 0) … }`, then their `xor`):

```text
clang --target=aarch64-unknown-linux-gnu -O2 -S f.ll        (18.1.8 to 22.1.8)
  stp x29, x30, [sp, #112]
  mov x29, x0
```

`x29` holds the first call's result. With `"frame-pointer"="non-leaf"` on the function, it is `add x29, sp, #…`.

## What it costs

No result is wrong, and a debugger with the unwind information of `-g` finds the callers. A profiler or a crash handler that
follows the frame pointers (`perf record --call-graph fp`, eBPF, Instruments) loses the callers of each such function, and Apple's
platform ABI asks for a valid frame record. Through C the same program has them.

Windows arm64 is not concerned: there clang 18 to 20 writes no attribute for C either, and from 21 on LLVM keeps `x29` free by itself.

## Root cause

`_fn_attrs` and `_fn_head` (`src/codegen/llvm/text.yo`) write `nounwind`, `uwtable` and the sanitizers' attributes alone.

## Repair

Write `"frame-pointer"="non-leaf"` on each definition for arm64 Linux, FreeBSD and macOS (every clang from the floor on reads it), as the C
compiler does. x64 macOS: clang writes `"all"` there. Measure what it costs in instructions.
