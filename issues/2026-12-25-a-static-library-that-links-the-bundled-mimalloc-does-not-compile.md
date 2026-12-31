# A static library that links the bundled mimalloc does not compile

**Severity:** S3 — a build that asks for `--static-library` and imports `std/heap/mimalloc` stops with a C compiler
error; no other kind of build is affected.

Found 2026-12-25 with yo v0.2.93 (Linux x86_64, clang 21.1.7), while reading how `static.c` joins the C compiler's line.

## Reproducer

`mi.yo`:

```yo
pragma(Pragma.AllowUnsafe);
link_bundled("mimalloc");
{ mi_version : c_mi_version } :: c_include("<mimalloc.h>", mi_version : (fn() -> i32));
mi_version :: (fn() -> i32)(unsafe(c_mi_version()));
export(mi_version);
```

`lib.yo`:

```yo
{ mi_version } :: import("./mi.yo");
double :: (fn(x : i32) -> i32)(x + mi_version());
export(double);
```

```text
$ yo compile lib.yo --static-library -o libx
clang: error: cannot specify -o when generating multiple output files
yo: error: compile: C compiler failed (exit 1) on libx.c
```

## Root cause

`run_compile` (`src/cli.yo`) puts mimalloc's `static.c` on the recorded C compiler line as a source. The line of a static
library is `cc … static.c -c -fPIC lib.c -o lib.o`: two sources with `-c` and one `-o`.

## Fix

Leave `static.c` out of the library's `-c` line and give `ar` the object of `_mimalloc_object` as a second member,
compiled with `-fPIC` as the library is. A test: the reproducer as a CLI case that links the archive into a program.
