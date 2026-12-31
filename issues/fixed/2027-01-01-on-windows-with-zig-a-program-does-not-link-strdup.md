# On Windows with `--cc zig`, a program with an async runtime does not link: `strdup` is undefined

**Severity:** S2 (on Windows, no test file built with `--cc zig` for the machine's own target links, 150 of 150; clang is
unaffected)

Found by the LLVM gate on Windows x64 (run 52984688395, zig 0.16.0). It has nothing to do with the backend: the function is
in the C of the runtime.

## Reproducer

On Windows, `yo test ./std --c-compiler zig --disable-sanitize`, or any program that awaits:

```text
lld-link: error: undefined symbol: strdup
>>> referenced by ….bin_chunk000.c:10879
>>>               ….o:(__yo_async_getaddrinfo_op)
```

## Root cause

Microsoft's C library has `_strdup`. The name `strdup` is in `oldnames.lib`, which clang links on its own and zig does not.
`src/codegen/async/runtime-dns.yo` called it: every undefined symbol of that run (162 of them) is this one.

## Repair

The runtime calls `_strdup` on Windows. In run 53016292665 the 22 test files of std pass with zig on Windows x64, and 129 of the
132 files of the suite's quarter; none of the other three is red by this (`chmod`:
`issues/fixed/2027-01-01-on-windows-with-zig-a-c-function-with-an-old-name-does-not-link.md`).

Beside it, each build with clang on Windows printed four or five warnings about the runtime's own C ("'getenv' is
deprecated", "'_wopen' is deprecated", "'strncpy' is deprecated"). The C now defines `_CRT_SECURE_NO_WARNINGS`, first.
