# Binding the result of a libc function declared with `ssize_t` emits C that does not compile on Windows

**Severity:** S3 — a compile error in the C on Windows only; a cast at the call avoids it.

## Reproducer

```yo ignore
libc_unistd :: import("std/libc/unistd");
wrote := unsafe(libc_unistd.write(fd, (*void)(p), usize(4)));
```

With `--target x86_64-pc-windows-msvc` the emitted C holds `ssize_t _w = write(...)`, and clang with the MSVC
headers says:

```text
error: use of undeclared identifier 'ssize_t'
```

`i64(unsafe(libc_unistd.write(...)))` compiles, because no variable of the type is emitted.

## Root cause

std's libc bindings name the C type `ssize_t` as the result type, and a binding of that type is declared with the C
name. MSVC's headers have `SSIZE_T` (in `<BaseTsd.h>`) and no `ssize_t`; MinGW's have it, so `zig cc` accepts the
same C and a cross build with it does not show the fault.

## Fix shape

Either the Windows runtime's prelude declares `typedef intptr_t ssize_t;` when the headers do not, or the bindings
return a Yo integer type.
