# A shared library built through LLVM exports the runtime as well

**Severity:** S3 (names in the export table that nobody asked for; the library works, and LLVM is not the default backend)

## Reproducer

`yo build` in the fixture of the CLI case `build-shared-library` on Windows x64 (run 53076338263), then
`llvm-readobj --coff-exports libadd.dll`. Through C the library exports `add`. With `YO_BACKEND=llvm` it exports every function of the
runtime's C unit too: `__yo_arc_release_weak_held_l9941302321870292810`, `__yo_ll_check_failed_l9941302321870292810` and so on, more
than a hundred.

## Root cause

Through C the whole library is one unit and its helpers are `static`. Through LLVM it is several units, the C of the runtime and the IR.
A function that two of them need is global, with a mark of the library in its name (`library_names` in
`src/codegen/chunk-assembly.yo`), and nothing said that it is not an export. On Linux and macOS a global function of a shared library is
exported. On Windows the linker for `-gnullvm` exports every global function when none is marked.

## Fix

What `library_names` has a name for is `hidden` in the IR, and the C units of a library are compiled with `-fvisibility=hidden`, where the
exports say `default`. For `-gnullvm` clang hands that on to the linker (`-exclude-symbols`). C files that the user adds
(`--extern`) export what they did. Test: the CLI case `backend-llvm-a-library-exports-its-own-names`.
