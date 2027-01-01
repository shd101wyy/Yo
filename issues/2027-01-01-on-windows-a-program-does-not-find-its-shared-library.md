# On Windows a program does not find the shared library it is linked with

**Severity:** S2 (`yo build run` ends with -1 and no reason for each program that links a `build.shared_library`; the program itself is right)

## Reproducer

The CLI case `build-shared-library` on Windows x64 and arm64, through C and through LLVM (run 53076338263):

```text
$ yo build run
Building add → yo-out/x86_64-pc-windows-gnullvm/lib/libadd.dll
Building demo → yo-out/x86_64-pc-windows-gnullvm/bin/demo.exe
Error: Executable exited with code -1
```

With `yo-out/x86_64-pc-windows-gnullvm/lib` first on `PATH` the same `demo.exe` prints `7` and ends with 0.

## Root cause

On Linux and macOS the library's directory travels with the program as an rpath (`_collect_linked_shared_libs` in
`src/build-runner.yo`). Windows has none. It looks in the program's own directory, in the system's and in `PATH`, and the library lies
in `lib/` beside `bin/`.

## Way around

Put the `lib` directory on `PATH`, or copy the `.dll` beside the program.

## To do

Put a copy of each linked `.dll` beside the program when it is built, so that it also runs without `yo build run`, and say why a program
did not start in place of `-1`.
