# `--cc zig` with `--target` hands Zig a triple it cannot parse

**Severity:** S2 — a cross build with `--cc zig` fails for every target, though the manual offers Zig as the compiler that needs no other toolchain.

- Filed: 2026-12-25, found while measuring for `plans/backlog/BUNDLED_TOOLCHAIN.md`. Status: fixed (v0.2.97, BUNDLED_TOOLCHAIN stage S1).
- Seen on the released v0.2.93 (Linux x86_64) with Zig 0.16.0.

## Reproducer

Any program, for instance:

```yo
{ println } :: import("std/fmt");
main :: (fn() -> unit)({
  println("hello");
});
export(main);
```

```bash
yo compile hello.yo --cc zig -t x86_64-unknown-linux-musl -o hello
yo compile hello.yo --cc zig -t aarch64-apple-darwin -o hello
yo compile hello.yo --cc zig -t x86_64-pc-windows-gnu -o hello.exe
```

```text
error: unable to parse target query 'x86_64-unknown-linux-musl': UnknownOperatingSystem
yo: error: compile: C compiler failed (exit 1) on hello.c
error: unable to parse target query 'aarch64-apple-darwin': UnknownOperatingSystem
error: unable to parse target query 'x86_64-w64-mingw32': UnknownOperatingSystem
```

The same C compiles and links when Zig is given its own spelling by hand
(`zig cc -target x86_64-linux-musl`, `aarch64-macos`, `x86_64-windows-gnu`).

## Root cause

`src/cli.yo` passes `--target=${clang_triple(&target)}` to every compiler but `emcc`. `clang_triple`
(`src/target.yo`) returns the canonical Rust triple, or LLVM's MinGW and WASI spellings. `zig cc` takes Zig's own
target form, `<arch>-<os>[-<abi>]` with no vendor word: `x86_64-linux-musl`, `aarch64-macos`,
`x86_64-windows-gnu`, `wasm32-wasi`.

A second effect of the same line: on a Windows host with no `--target`, the flag is passed only when the compiler's
name contains `clang`, so `--cc zig` builds for Zig's default, `windows-gnu`, while Yo's target is the `-msvc`
triple.

## Fix

`zig_triple` (`src/target.yo`) spells a target as Zig does, and `src/cli.yo` passes it for `--cc zig`: with every
`--target`, and on a Windows host without one, where Zig's own default is another target than Yo's. The spellings are
pinned by `tests/internal/toolchain.test.yo`, the command line by the CLI case `cc-zig-is-given-its-own-triple`, whose
`zig` is a script.
