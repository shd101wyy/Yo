# On Windows a shared library built through LLVM exports the runtime as well

**Severity:** S3 (names in the export table that nobody asked for; the library works, and LLVM is not the default backend)

## Reproducer

`yo build` in the fixture of the CLI case `build-shared-library` on Windows x64 (run 53076338263), then
`llvm-readobj --coff-exports libadd.dll`. Through C the library exports `add`. With `YO_BACKEND=llvm` it exports every function of the
runtime's C unit too: `__yo_arc_release_weak_held_l9941302321870292810`, `__yo_ll_check_failed_l9941302321870292810` and so on, more
than a hundred.

## Root cause

Not looked at closely. Through C the whole library is one unit and its helpers are `static`. Through LLVM the runtime is a unit of its
own, so its functions are global. A linker for `-gnullvm` exports every global function of a DLL in which none is marked as exported.

## To do

Mark what the library exports, before LLVM is the default on Windows (`plans/backlog/LLVM_BACKEND.md` §7.2).
