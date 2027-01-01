# `yo test --target <foreign triple>` starts the program it made, and has no way to only compile and link it

**Severity:** S3

**Found:** 2026-12-31, by linking tests for `x86_64-pc-windows-gnu` on Linux under WSL (LLVM_BACKEND §7.2, Windows).

## Reproducer

On Linux x64 under WSL, with zig on the `PATH`:

```bash
yo test tests/generators.test.yo --cc zig --target x86_64-pc-windows-gnu --std-path ./std
```

Each test is reported as failed:

```text
Test failed with exit code 2304
yo test: YO_TEST_PART is not set, so no test ran
```

WSL gives a Windows program to the Windows of the machine, so `yo` started one process there for each test. The person who
typed the command wanted to know whether the tests compile and link for that target. Elsewhere the same command compiles
the program and then fails to start it, once for each test. The variables that choose the test (`YO_TEST_PART`,
`YO_TEST_INDEX`) do not cross to Windows, so no test ran; a program that needs no variable would have.

## Root cause

`yo test` runs the binary of every target but the two of WebAssembly directly (`_run_test_binary`, `src/cli.yo`). It does not
ask whether the target is the host's. No option stops after the link, and `--list` compiles nothing.

## Proposal

1. `yo test --no-run`: compile and link each batch, report one line for each file, exit 1 when one does not compile. Cargo has
   the same option under the same name.
2. A target that this host does not run is an error before anything is compiled, with the option as its help:

```text
error: this machine (x86_64-unknown-linux-gnu) does not run programs for x86_64-pc-windows-gnu
  = help: compile the tests without running them: --no-run
```

   A host runs its own architecture and system, whatever the C library (`-musl` on a `-gnu` host), and WebAssembly through
   wasmtime and node.

Until then: take the execute permission off what the linker writes, or use `yo compile` on a program with a `main`.
