# A C function that returns twice returns once when its caller is LLVM IR

**Severity:** S2: a wrong result without a word, only with `YO_BACKEND=auto` or `llvm`. The default C backend is right.

**Fixed in v0.2.98.** A condition of the LLVM printer as the default ([LLVM_BACKEND](../../plans/backlog/LLVM_BACKEND.md) §7.2, item 7) until then.

## Reproducer

`j.h`:

```c
#include <setjmp.h>
#include <stdlib.h>
static inline void* room(void) { return calloc(1, sizeof(jmp_buf)); }
#define mark(p) setjmp(*(jmp_buf*)(p))
static inline void leap(void* p, int v) { longjmp(*(jmp_buf*)p, v); }
```

```yo
{ println } :: import("std/fmt");
{ room, mark, leap } :: c_include("\"j.h\"", room : (fn() -> *void), mark : (fn(p : *void) -> i32), leap : (fn(p : *void, v : i32) -> unit));
deep :: (fn(p : *void, n : i32) -> unit)(if(n == i32(0), unsafe(leap(p, i32(7))), unsafe(deep(p, n - i32(1)))));
main :: (fn() -> unit)({
  p := unsafe(room());
  k := unsafe(mark(p));
  println(`mark ${k}`);
  if(k == i32(0), unsafe(deep(p, i32(5))));
  println("end");
});
export(main);
```

Linux x86-64, on 2026-12-30, the published v0.2.96 and the compiler of 3e61ef67e9 (v0.2.97) alike:

| | `-O0` | `-O2` |
| --- | --- | --- |
| C (the default) | `mark 0`, `mark 7`, `end` | the same |
| `YO_BACKEND=auto` | `mark 0`, `end`, exit code 0 | `mark 0`, then a panic, `integer addition overflow` in `std/collections/array-list.yo` |

## Cause

IR calls a function of a header through a function of the C unit (`c_call`, `src/codegen/llvm/boundary.yo`), because the name may be a macro. `setjmp` keeps the frame that called it, which is that function's. It has returned when `longjmp` comes back to it, and other calls have written over its frame.

A direct call of an `extern("c")` function from IR would need the attribute `returns_twice` on the call. The printer does not write it. One run of that
form, with `_setjmp` at `-O0`, gave the right answer, which nothing promises.

## Repair

The caller stays in C with `auto`, and `llvm` refuses it with a message (`_left_to_c`, `src/codegen/llvm/calls.yo`).

1. **By what clang says**, because a macro can have any name, as `mark` above. In the IR that clang makes of a C function whose body
   is `return mark(a0);`, the call is one of a function with the attribute `returns_twice`. Clang 18, 21 and 22 say so. The facts
   probe (`src/codegen/llvm/probe.yo`), which already compiles the program's headers to IR before the first body is printed, asks
   it for each function of a header that a body names. One that clang gives no answer for keeps its caller in C too, with that as the reason.
2. **By name** for a function that the program declares itself (`extern("c")`), of which clang knows nothing else: `setjmp`,
   `sigsetjmp`, `vfork`, `getcontext` and their variants. One that returns twice under another name is not found, and C has the same
   gap: nothing tells clang.

Tests: the CLI case `backend-auto-keeps-a-second-return-in-c`; `tests/internal/llvm-probe.test.yo`, "a call that returns twice is
told by its attribute".
