# An optimized chunked build fails on Windows, because ThinLTO needs lld

**Severity:** S3 — `yo compile --emit-chunks N` with an optimization level fails on Windows. So does `YO_BACKEND=auto` with one. `yo build` splits only a build without optimization, which works. Workarounds: `--no-chunk-lto`, or `--cflags -fuse-ld=lld`.

**Found:** 2026-12-29, with the released v0.2.96 on `windows-latest` (clang 20.1.8) and `windows-11-arm` (clang 23.1.3), CI run 52546451696. **Status:** fixed (v0.2.97).

## Reproducer

```bash
yo compile h.yo --emit-chunks 2 --optimize 2 --cc clang -o h.exe
```

```text
clang: error: LTO requires -fuse-ld=lld
yo: error: compile: C compiler failed (exit 1) on h_chunk000.c
```

Without `--optimize`, without `--emit-chunks`, with `--no-chunk-lto` or with `--cflags -fuse-ld=lld` the program is built and runs.

## Root cause

A chunked build at `-O1` or above passes `-flto=thin` (`_chunk_lto_arg`, `src/cli.yo`). On Windows clang links with Microsoft's `link.exe` by default, which reads no bitcode, so clang refuses the flag unless lld is named. It does so on a compile line too. No CI leg builds chunks with an optimization level on Windows.

## Fix

`_chunk_lto_linker_arg` names lld wherever `-flto=thin` is passed for a Windows target. The installers of LLVM and of Visual Studio's clang have lld beside clang. Test: `tests/internal/chunk-lto-arg.test.yo`.
