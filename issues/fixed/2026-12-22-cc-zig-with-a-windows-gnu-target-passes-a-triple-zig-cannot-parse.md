# `--cc zig` with a `windows-gnu` target passes zig a triple it cannot parse

**Severity:** S2 — `yo compile --target x86_64-pc-windows-gnu --cc zig` fails on every program with a C compiler error that names no Yo setting, so zig cannot cross-compile to Windows.

**Fixed (2026-12-31):** `zig_triple` (34e1445029, #2818) gives zig its own spelling; the reproducer cross-compiles (not run). Pinned in `tests/internal/toolchain.test.yo`.

**Status:** open when filed. Found 2026-12-22 with the v0.2.91 release, on Linux x86-64.

## Reproducer

```yo
{ println } :: import("std/fmt");

main :: (fn() -> unit)({
  println("hi");
});

export(main);
```

```
$ yo compile tmp/fixme.yo --target x86_64-pc-windows-gnu --cc zig -o tmp/fixme.exe
error: unable to parse target query 'x86_64-w64-mingw32': UnknownOperatingSystem
yo: error: compile: C compiler failed (exit 1) on tmp/fixme.c
```

## Root cause

`src/cli.yo` passes `--target=${clang_triple(&target)}` to every C compiler but emcc. `clang_triple` (`src/target.yo`) writes MinGW as `<arch>-w64-mingw32`, LLVM's spelling. zig has its own target syntax (`x86_64-windows-gnu`) and rejects that one. `--emit-c --skip-c-compiler` followed by `zig cc -target x86_64-windows-gnu` builds the program, so only the triple is wrong.

## Fix direction

Give zig its own spelling (`<arch>-<os>-<abi>`) where the C command is built, and check the other canonical triples against `zig targets` in the same change. The test belongs beside the triple cases of `tests/internal/target.test.yo`.
