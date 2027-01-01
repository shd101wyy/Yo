# A program linked with mold fails at the option `-t`

**Severity:** S2 — where the C compiler links with mold (`--cflags -fuse-ld=mold`, or a system whose linker it is), no program links. `--no-cache` links it.

**Found:** 2027-01-02, by the link tests of OpenSSL with each linker. Since v0.2.96 (#2862).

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

## Fix direction

`-Wl,--trace` for a linker of ELF: GNU ld, gold and lld have both names, Apple's has `-t` alone, and `zig cc` is to be checked. mold writes `trace: <path>` on each line, which
`_listed_file` (`src/shared-cache.yo`) has to read too, or the build is never shared. A test links with mold where CI has it, or with a script in its place.
