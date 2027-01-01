# A program linked with mold fails at the option `-t`

**Severity:** S2 — where the C compiler links with mold (`--cflags -fuse-ld=mold`, or a system whose linker it is), no program links. `--no-cache` links it.

**Status: FIXED** (2027-01-02, v0.2.100). **Found:** the same day, by the link tests of OpenSSL with each linker. Since v0.2.96 (#2862).

## Reproducer

```text
$ yo compile hello.yo -o hello --cc clang --cflags -fuse-ld=mold
mold: fatal: unknown command line option: -t
clang: error: linker command failed with exit code 1 (use -v to see invocation)
yo: error: compile: C compiler failed (exit 1) on hello.c
```

mold 3.0.0, on Linux x64, through C and through LLVM.

## Cause

A build that can be shared asks the linker for the files that it reads, with `-Wl,-t` (`_finish_cc_plan`, `src/cli.yo`). mold knows the long name alone, `--trace`.

## Fix

`-Wl,--trace` for a Linux target and `-Wl,-t`, as before, for macOS (`_list_of_inputs_flag`, `src/cli.yo`). `_listed_file` (`src/shared-cache.yo`) takes off the word `trace: ` that mold
writes in front of each file. What each linker takes, tried on Linux x64:

| Linker | `-t` | `--trace` |
| --- | --- | --- |
| GNU ld 2.44, gold, lld 21, the bundled lld | yes | yes, the same list |
| mold 3.0.0 | no | yes, `trace: <file>` |
| `zig cc` 0.16; the bundled lld for `x86_64-pc-windows-gnullvm` | no | no |

The last two are never asked: a build is shared only for Linux and macOS, and only with `cc`, `gcc`, `clang` or the bundled toolchain.

**Tests:** `tests/cli-cases/shared-build-linked-with-mold` links with a script that has no `-t`, as mold has none, and asks for the same program after its archive changed;
`tests/internal/shared-cache.test.yo` reads a list as mold writes it.
