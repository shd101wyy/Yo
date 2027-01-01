# With `--cc clang` on Windows a shared library exports nothing

**Severity:** S3 (`build.shared_library` with Visual Studio's libraries alone; the default, the bundled toolchain, is not affected)

## Reproducer

Read from the code and from what clang writes for the target, not run: `yo build run --cc clang` in the fixture of the CLI case
`build-shared-library` on Windows.

## Root cause

- For `-pc-windows-msvc` a linker exports only what is marked with `dllexport`. The C of a library marks nothing, and neither does its
  IR. For `-gnullvm` the linker exports every global function when none is marked, so the default works.
- The program is linked with `-ladd`, which clang hands to the linker as `add.lib`. The library `libadd.dll` has its import library
  beside it as `libadd.lib`.

## Way around

Leave `--cc clang` out, or link the library statically (`build.static_library`).

## To do

`dllexport` on the exports for this target, in C and in the IR, an import library by the name the program asks for, and the case on a
Windows runner with `--cc clang`.
