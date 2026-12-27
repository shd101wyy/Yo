# A chunked rebuild links objects compiled with an old layout

**Severity:** S1 — a rebuild of a program that is emitted in chunks, which a debug `yo build` does by default, can link
objects that read a struct at its old offsets. The program computes wrong values, with no message.

Found 2026-12-27 on Linux x86_64, while the object cache was read for a cache shared by all worktrees.

## Reproducer

`tests/cli-cases/chunk-cache-names-the-shared-header`: twelve functions read `p.b` of `P :: struct(a : i64, b : i64)`.
The second build has the two fields in the other order and another constant in `main`.

```text
$ yo compile main.yo --emit-chunks 8 -o app && ./app
chunks: 8 unit(s), 0 cached, 8 to compile (jobs=8)
1 1000 1001 1012
$ yo compile main.yo --emit-chunks 8 -o app && ./app
chunks: 8 unit(s), 6 cached, 2 to compile (jobs=8)
2 1000 3 14
```

With the `.o` files deleted the second program prints `2 1000 1001 1012`, which is right.

## Root cause

The stamp of an object held the hash of the unit's own text, the flags, the C compiler and `CURRENT_YO_VERSION`. The
unit's text names the shared header (`#include "app_shared.h"`) and the header holds the layouts, the inline helpers
and the constants of the runtime. A type's C name is a hash of its declaration and its field types, so two fields of
one type that change places leave the name, and the text of each function that reads them, as they were.

## Fix

The hash of a unit covers the shared header's text (`src/cli.yo`, where the units are written). An edit that changes the
header compiles every unit again.
