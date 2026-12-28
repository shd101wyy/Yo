# An empty `XDG_CACHE_HOME` puts the cache at the root of the file system

**Severity:** S3 — with the variable set and empty, every command that writes the cache fails with `permission denied` and
no path.

**Status:** fixed 2026-12-28. **Found:** 2026-12-28, by the first use of `--cc bundled` with `XDG_CACHE_HOME=`.

## Reproducer

```text
$ XDG_CACHE_HOME= yo compile hello.yo --cc bundled -o hello
Fetching the C toolchain 22.1.8-1 (32 MB), once for every project...
yo: error: permission denied
```

Without the variable the same command puts the toolchain in `~/.cache/yo` and compiles.

## Cause

`get_global_cache_dir` (`src/cache.yo`) takes any value of `XDG_CACHE_HOME`, so the empty one gives `/yo`. The XDG base
directory specification says that an empty variable counts as one that is not set. By its code, `YO_CACHE_DIR` has the same
fault: empty, `/store` and `/toolchains` are at the root too (read, not run).

## Fix

`get_global_cache_dir` takes a variable only when it is not empty. `config_dir`, `cache_dir` and `temp_dir` of `std/env` had
the same fault and do the same now. The directories of the cache are made by `make_dir` (`src/cache.yo`), whose error names
the directory.

Tests: `tests/os/env.test.yo`, and the CLI cases `cache-an-empty-variable-is-not-set` and `cache-that-cannot-be-made-is-named`.
