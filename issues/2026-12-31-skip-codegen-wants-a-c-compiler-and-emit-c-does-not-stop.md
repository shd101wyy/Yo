# `yo compile --skip-codegen` wants a C compiler, and `--emit-c` does not stop as its help says

**Severity:** S3

Found on Alpine without a C compiler, while the options that use the image of std were listed
(`scripts/check-std-image-flags.sh`).

1. `--skip-codegen` evaluates and writes no C, but `yo compile` looks for a C compiler before it evaluates
   (`src/cli.yo`, `if((cc == "") && !skip_cc, …)`), and fails without one:

   ```bash
   yo compile main.yo --skip-codegen
   # Fetching the C toolchain 22.1.8-3 (44 MB), once for every project...
   # yo: error: … DNS lookup failed for github.com: temporary resolver failure
   ```

   With a network it downloads 44 MB for a command that compiles no C. `--skip-codegen --skip-c-compiler` works.

2. `yo compile --help` says of `--emit-c`: "Print the generated C to stdout and stop". It prints the C and goes on to
   compile and link; `--skip-c-compiler` stops it (the comment above `if(emit_c, …)` in `src/cli.yo` says so).

## Repair

`skip_codegen` implies `skip_cc` where the compiler is chosen; the help of `--emit-c`, in both languages, says that
`--skip-c-compiler` stops there. A CLI case with a `PATH` without a C compiler fails before it.
