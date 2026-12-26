# The chunk object cache serves one C compiler's objects to another

**Severity:** S2 — `--emit-chunks` with another `--cc`, or after the C compiler was upgraded, links the objects of the
compiler used before, and says `cached`.

Found 2026-12-25 with yo v0.2.93 (Linux x86_64), while giving mimalloc's object a cache of its own.

## Reproducer

```text
$ yo compile hello.yo --emit-chunks 2 --cc clang -o app
chunks: 2 unit(s), 0 cached, 2 to compile (jobs=8)
$ yo compile hello.yo --emit-chunks 2 --cc gcc -o app
chunks: 2 unit(s), 2 cached, 0 to compile (jobs=8)
```

The second build has not run gcc on any unit. `hello.yo` is any program.

## Root cause

The comment on `_compile_chunks_parallel` (`src/cli.yo`) says that the key holds the compiler version. The stamp was the
hash of the unit's text, the flags and `CURRENT_YO_VERSION`: Yo's version, and nothing about the C compiler.

## Fix

The stamp also holds `_cc_identity`: the name the C compiler is run by and what its `--version` prints. The bundled
mimalloc's object uses the same function. Test: `tests/cli-cases/chunk-cache-names-the-c-compiler`.
