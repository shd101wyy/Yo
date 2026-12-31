# On Windows with `--cc zig`, a program that sets a file's permissions does not link: `chmod` is undefined

**Severity:** S3 (one function of std, and a program's own bindings; with zig for an `-msvc` target alone, and the link says so)

Found by the LLVM gate on Windows x64 (run 53016292665, zig 0.16.0), after `strdup` was repaired
(`issues/fixed/2027-01-01-on-windows-with-zig-a-program-does-not-link-strdup.md`).

## Reproducer

On Windows: `yo test tests/fs/fs-convenience.test.yo --c-compiler zig --disable-sanitize`

```text
lld-link: error: undefined symbol: chmod
```

## Root cause

`std/fs/file` calls `chmod` of `std/libc/sys/stat`, a binding of the C name. Microsoft's name is `_chmod`; the POSIX names are
in `oldnames.lib`, which clang links on its own and zig does not. A program that binds `getpid`, `isatty` or `unlink` itself
meets the same.

## Repair

`yo` passes `-loldnames` to zig when it links for an `-msvc` target (`src/cli.yo`); the CLI case
`cc-zig-is-given-its-own-triple` has the option. With it, std and a quarter of the language suite pass
through zig 0.16.0 on Windows x64, `fs-convenience` among them (run 53034711945).
