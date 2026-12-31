# std's page allocator does not compile on Windows

**Severity:** S2 — a program that imports `std/heap/page` or `std/sys/pages` is refused on Windows. On develop only: it came with #2789 and is in no release.

## Error

```
error[E1001]: Making a function value of the extern "c" function 'VirtualAlloc' is a raw operation: it must be written inside `unsafe(...)`.
    --> std/sys/pages.yo:220:19
```

Found by develop's Windows arm64 job (`std/heap/page.test.yo`, run 52033720357).

## Cause

#2789 made the function value of a C function a raw operation. `map_aligned` stores `VirtualAlloc` and `VirtualFree` in a struct in its Windows branch. `yo check ./std` evaluates for the host, so no gate on Linux read that branch.

## Fix

The two values are written `unsafe(VirtualAlloc)` and `unsafe(VirtualFree)`. `scripts/check-std-targets.sh` compiles each platform-dependent module of std for Windows, macOS and wasm without a C compiler. It names this error on the old file, and nothing else.
