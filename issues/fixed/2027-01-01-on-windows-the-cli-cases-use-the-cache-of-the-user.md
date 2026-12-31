# On Windows the CLI cases use the user's own cache, and `cache-gc` deletes from it

**Severity:** S3 (a script of this repository on Windows alone; no user of `yo` runs it, and what it deletes can be fetched again)

## Reproducer

On Windows, twice: `scripts/cli-diff-test.sh --record cache-gc cache-gc-toolchains mimalloc-object-cache`, then the same without
`--record` (run 53016292665, both chips):

```text
< Kept 1 tree(s) referenced by 1 project(s); removed 0 tree(s), 0 mirror(s), 0 tag list(s), 0 context index(es), 55 compiled object(s), 0 C toolchain(s); forgot 0 project(s) whose yo.lock is gone.
> Kept 1 tree(s) referenced by 1 project(s); removed 2 tree(s), 2 mirror(s), 2 tag list(s), 0 context index(es), 199 compiled object(s), 0 C toolchain(s); forgot 2 project(s) whose yo.lock is gone.
```

## Root cause

A case gets a `HOME` of its own, and `yo`'s cache follows it on Linux and macOS. On Windows the cache is
`%LOCALAPPDATA%\yo\cache` (`src/cache.yo`), so all cases shared one, and it was the user's. A case then found units that an
earlier one had compiled (`build-cache`, `chunk-cache-names-the-c-headers`, `compile-emit-chunks-memory-cap`), and `yo cache gc`
removed what others had put there.

## Fix

On Windows the harness sets `XDG_CACHE_HOME` to `.cache` in the case's own `HOME`, which `yo` asks before the platform's place.
The CLI part of `backend-llvm.yml` shows it: the cases above no longer differ between two runs.
