# A static Linux program cannot start a child in another directory

**Severity:** S2 — `Command.current_dir` and `spawn_cwd` fail with `ENOSYS` in every static program, though the C library has the function.

- Filed: 2026-12-28, found by the gate G-T of `plans/backlog/BUNDLED_TOOLCHAIN.md` on Alpine, the first run of the test suite as static programs. Status: fixed (v0.2.97).
- Affects `--static` with any C compiler, and every program of `--cc bundled` for musl.

## Reproducer

`tests/process/command.test.yo`, built for `x86_64-unknown-linux-musl` with `--cc bundled`:

```
  ✗ spawn_cwd runs the child in the requested directory
    Test failed with exit code 6
  ✗ Command.current_dir runs the child in the requested directory
    Test failed with exit code 6
```

## Root cause

The runtime (`src/codegen/async/runtime-io-common.yo`) declares `posix_spawn_file_actions_addchdir_np` weak, so that a
program still links with a C library that has no such function, and reports `ENOSYS` when its address is null. A linker
takes a member out of a static library only for a strong undefined name. In a static program nothing else names the
function, so its member stays in `libc.a` and the address is null.

Measured with a C program that prints whether the address is null: static programs say `ENOSYS` with gcc, clang and lld on
Alpine 3.19 and 3.20 and with the bundled toolchain.

## Fix

`src/cli.yo` passes `-Wl,-u,posix_spawn_file_actions_addchdir_np` to a static Linux link. The linker then looks for the name
in the library as for a strong one. GNU ld and lld both link without an error when no library has the name. The CLI case
`cc-bundled-runs-the-toolchain` pins the flag, and G-T runs the two tests as static programs.

A program that somebody links from emitted C by hand with `-static` needs the flag as well.
