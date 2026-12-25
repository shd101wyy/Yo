# Every build that links mimalloc compiles it again

**Severity:** S3 — a program that declares `global_allocator :: Mimalloc;` pays for one more compile of a 15,396-line C
file on every build: 15.5 s at `-O2` with clang 21.1.7 for a program of 13 lines.

Measured 2026-12-25 for `plans/backlog/BUNDLED_TOOLCHAIN.md` §9.

## Root cause

`link_bundled("mimalloc")` put `vendor/mimalloc/src/static.c` on the C compiler's link line as a source. The object
cache of a chunked build covers the emitted units and nothing else, and a build of one file has no object cache.

## Fix

`_mimalloc_object` (`src/cli.yo`) compiles `static.c` with the program's own flags, less those that only the linker
reads, into `<cache>/objects/<key>.o`, and the link line names that object. The key is the hash of

- the C compiler's name and its `--version`;
- the flags, which hold the optimization level, the target, the sanitizer, the sysroot and the LTO mode;
- the output of `cc -E -dD`: the text of the source and of every header it read, and every macro that the target, the
  processor (`-march=native`) and the flags define;
- the current directory, when the object records it (`-g`).

`YO_BUILD_NO_CACHE=1` compiles the source on the link line as before, and so does a build whose cache directory cannot
be written. `yo cache clean` and `yo cache gc` empty `objects/`.

Tests: `tests/cli-cases/mimalloc-object-cache` (hits and misses of real builds) and
`tests/internal/mimalloc-object-key.test.yo` (each input of the key, the target included).
