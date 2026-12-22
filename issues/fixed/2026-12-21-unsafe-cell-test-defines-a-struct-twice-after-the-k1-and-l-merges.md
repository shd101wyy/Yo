# `tests/unsafe-cell.test.yo` defines `_UcH` twice after the K1 and L merges

**Severity:** S3: a test file does not compile, so its 29 tests do not run. No compiler or std code is wrong.

**Found:** 2026-12-21, by lane `v91-fix-k1-origins`, running the file with its stage 1 on develop `e8945b56ac`.

## Reproducer

On develop `e8945b56ac`, with any stage 1 built from it:

```sh
yo test ./tests/unsafe-cell.test.yo --parallel 1 --std-path ./std
```

The batch fails to compile and 0 of 29 tests run. `_UcH` is defined at line 275 and again at line 537.

## Root cause

K1 (#2589) added `_UcH :: struct(tag : i32, c : _UcCounter)`. This is the row for a cell reached through a shared reference. The L fix (#2592) added `_UcH :: struct(r : &str)` for its rule U rows. Each branch compiled on its own. The merge applied cleanly, but it put both definitions in one module. The coordinator's post-merge check of L ran a stage 1 built before K1, and it did not run this file.

## Fix

K1's struct is renamed `_UcCellHolder` (lines 272–278). L's `_UcH` keeps its name.

## Verification

Tested with arena-std's stage 1 `bin-r2`, which was built from develop after K1 and L:
- `yo test ./tests/unsafe-cell.test.yo --parallel 1 --std-path ./std` gives rc=0, 29 passed.
- `yo fmt --check` gives 0 unformatted.
