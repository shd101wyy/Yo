# On Windows, `yo compile -o C:\dir\a` builds without the sanitizer, or not at all

**Severity:** S3: without the sanitizer the build goes on, with a warning that names another cause; in chunks the C compiler reports an error. A relative output path avoids both. `yo test` is not affected, its paths are relative.

**Fixed in v0.2.98.**

## Reproducer

On Windows, with an output path that has a drive and backslashes only:

```
> yo compile a.yo --cc clang --sanitize address -o C:\Temp\a
./C:\Temp\a.asan_probe: line 1: ./C:\Temp\a.asan_probe: No such file or directory
AddressSanitizer is not functional with this compiler setup (likely a version mismatch between clang and the ASAN runtime library). Skipping sanitizer.
```

With `--emit-chunks 2` and a path with `\U` in it, the C compiler refuses the chunk:

```
#line 3039 "C:\Users\me\a_chunk000.c"
            ^ error: \U used with no following hex digits
```

## Cause

1. `_asan_runtime_is_usable` compiles a small program beside the output and starts it through `sh`. A name without a `/` got a `./` in front, so that `sh` does not look for it on `PATH`. `C:\Temp\a` has no `/`.
2. `_ca_patch_chunk_markers` wrote the chunk's name between quotes as it is. In every other `#line` directive the emitter doubles the backslashes.

## Fix

1. A name with a drive is a path too.
2. The chunk's name goes through the same `quote_c_filename`.

## Test

2 is `a chunk's name is quoted in its #line directives` in `tests/internal/chunk-assembly.test.yo`. 1 needs Windows: `backend-llvm.yml`, part `programs`, on `windows-x64`, where `scripts/backend-programs.py` compiles to such paths with `--sanitize address`.
