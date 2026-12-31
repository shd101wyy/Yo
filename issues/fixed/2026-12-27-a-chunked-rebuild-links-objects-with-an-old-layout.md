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

Two more ways to the same end, found while this was fixed:

- A build fails in the C compiler, or is stopped, after some units were compiled. With the first source back, the next
  build says `8 cached` and the program is the one of the edit that was taken back.
- A C header that a `c_include` names is edited. The next build says `2 cached` and links the old objects.

## Root cause

The stamp of an object held the hash of the unit's own text, the flags, the C compiler and `CURRENT_YO_VERSION`. The
unit's text names the shared header (`#include "app_shared.h"`) and the header holds the layouts, the inline helpers
and the constants of the runtime. A type's C name is a hash of its declaration and its field types, so two fields of
one type that change places leave the name, and the text of each function that reads them, as they were. What the
other headers hold was in no stamp either. And the stamps were written after the last unit, so a build that did not
get there left new objects beside old stamps.

## Fix

In `src/cli.yo`:

- The hash of a unit covers the shared header's text, so an edit that changes the header compiles every unit again.
- The stamp holds the hash of what the preprocessor prints for all preprocessor lines of the units (`_headers_hash`):
  the text and macros of every header, from whatever directory. It is run once for each build. When it fails, no
  object is reused.
- The stamp of a unit is removed before the unit is compiled.

On a Windows host every unit was compiled whenever one was missing; now only the missing ones are.

Tests: `tests/cli-cases/chunk-cache-names-the-shared-header`, `chunk-cache-after-a-failed-build` and
`chunk-cache-names-the-c-headers`, and `tests/internal/mimalloc-object-key.test.yo`.
