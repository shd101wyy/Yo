# `yo compile --sanitize address -o C:\dir\a` builds without the sanitizer

**Severity:** S3: the build goes on, with a warning that names another cause. `yo test` is not affected, its paths are relative.

**Fixed in v0.2.98.**

## Reproducer

On Windows, with an output path that has a drive and backslashes only:

```
> yo compile a.yo --cc clang --sanitize address -o C:\Temp\a
./C:\Temp\a.asan_probe: line 1: ./C:\Temp\a.asan_probe: No such file or directory
AddressSanitizer is not functional with this compiler setup (likely a version mismatch between clang and the ASAN runtime library). Skipping sanitizer.
```

## Cause

`_asan_runtime_is_usable` compiles a small program beside the output and starts it through `sh`. A name without a `/` got a `./` in front, so that `sh` does not look for it on `PATH`. `C:\Temp\a` has no `/`.

## Fix

A name with a backslash is a path too.

## Test

`backend-llvm.yml`, part `programs`, on `windows-x64`: `scripts/backend-programs.py` compiles to such paths with `--sanitize address`.
