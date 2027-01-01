# The C of an `AtomicBool` does not compile with clang 16 and older

**Severity:** S3 — a program with an `AtomicBool`, a thread pool among them, does not build with clang 14, 15 or 16,
which are the clangs of Debian 12. The error is the C compiler's. clang 17 and newer, Apple clang 16 and gcc accept the C.

## Reproducer

```yo
{ println } :: import("std/fmt");
{ AtomicBool, MemoryOrder } :: import("std/sync/atomic");
main :: (fn() -> unit)({
  b := AtomicBool.new(true);
  println(`${b.load(MemoryOrder.SeqCst)}`);
});
export(main);
```

```bash
yo compile ab.yo --backend c --cc clang -o ab   # clang 16.0.6
```

```text
ab.c:2477:14: error: used type 'atomic_bool' (aka '_Atomic(bool)') where arithmetic or pointer type is required
1 error generated.
yo: error: compile: C compiler failed (exit 1) on ab.c
```

## Root cause

`AtomicBool.new` makes its slot with `atomic_bool(false)` (`std/sync/atomic.yo`), which is the C cast
`((atomic_bool)false)`. C11 6.5.4 allows a cast to an atomic scalar type, and clang refused one until release 17:

```c
#include <stdatomic.h>
#include <stdbool.h>
atomic_bool f(void) { return ((atomic_bool)false); }
```

The integer atomics have no such cast. A slot that starts as zeroed bytes and is written with `atomic_store` needs none.

Found with the C unit of a build through LLVM, which has the same cast.
