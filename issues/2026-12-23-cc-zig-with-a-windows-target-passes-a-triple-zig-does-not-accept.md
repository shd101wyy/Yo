# `--cc zig` with a Windows `--target` passes a triple that zig does not accept

**Severity:** S3 — a cross build for Windows with zig fails at the C compiler; there is no wrong output.

## Reproducer

On Linux, with v0.2.91:

```text
$ yo test tests/sys/file.test.yo --std-path ./std --target x86_64-pc-windows-msvc --cc zig
error: unable to parse target query 'x86_64-pc-windows-msvc': UnknownOperatingSystem
yo: error: compile: C compiler failed (exit 1) on ...
$ yo test tests/sys/file.test.yo --std-path ./std --target x86_64-pc-windows-gnu --cc zig
error: unable to parse target query 'x86_64-w64-mingw32': UnknownOperatingSystem
```

## Root cause

The target reaches the C compiler as `--target=<clang's triple>`. zig names targets `<arch>-<os>-<abi>` with no
vendor: `x86_64-windows-gnu`, `aarch64-windows-gnu`. Read from the errors and the command line `yo` prints; the
other targets were not tried.

## Fix shape

Where the driver's arguments are built (`src/cli.yo`), give zig its own spelling of the target.
