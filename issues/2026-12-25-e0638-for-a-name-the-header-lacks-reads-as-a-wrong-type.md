# E0638 for a name the header does not have reads as a wrong type

**Severity:** S3 — the program is refused, as it must be, but the headline and the help send the reader to the declaration's types when the platform has no such function.

- Filed: 2026-12-25 by the E0638 lane.
- Status: open. Reproduced on a stage 1 of `df0311f2ba` (Linux, clang 21; and for `x86_64-pc-windows-gnu` with the mingw headers).

## Reproducer

```yo
pragma(Pragma.AllowUnsafe);
{ println } :: import("std/fmt");
{ no_such_name } :: c_include("<stdlib.h>", no_such_name : (fn(x : int) -> int));
main :: (fn() -> unit)({
  r := unsafe(no_such_name(int(1)));
  println(&r);
});
export(main);
```

```text
error[E0638]: the function `no_such_name` is not declared as <stdlib.h> declares it
  --> tmp/fixme.yo:3:45
  |
3 | { no_such_name } :: c_include("<stdlib.h>", no_such_name : (fn(x : int) -> int));
  |                                             ^^^^^^^^^^^^
help: each argument must keep its value in the header's parameter type, and the result in the declared one; a parameter the header needs as a constant is written `comptime(name) : T`
help: run `yo explain E0638` for more information

note: the C compiler says: call to undeclared function 'no_such_name'; ISO C99 and later do not support implicit function declarations
  --> tmp/fixme.yo:3:45
```

A program for Windows that calls `std/libc/unistd`'s `getppid` meets the same text, at a line of `std/libc/unistd.yo` instead of its own call. Its note is "call to undeclared function 'getppid'" with the mingw headers, and "use of undeclared identifier 'pid_t'" with Microsoft's.

## Where a program meets it

Names `std/libc` declares and Windows does not have (every declaration compiled against Microsoft's headers for `x86_64-pc-windows-msvc` and `aarch64-pc-windows-msvc`):

- `unistd`: `getppid`, `getuid`, `geteuid`, `getgid`, `getegid`, `fork`, `pipe`, `readlink`, `sleep`, `usleep`, `sysconf`, `_SC_PAGESIZE`, `R_OK`, `W_OK`, `X_OK`, `F_OK`, `STDIN_FILENO`, `STDOUT_FILENO`, `STDERR_FILENO`
- `sys/stat`: `lstat`, `fchmod`, `mkfifo`, `S_IFSOCK`, `S_IFLNK`, `S_IFBLK`, `S_IFIFO`, `S_ISUID`, `S_ISGID`, `S_ISVTX` and the `S_IR*`, `S_IW*`, `S_IX*` permission bits
- `fcntl`: `fcntl`, the `F_*` commands, `O_SYNC`, `O_DSYNC`, `O_NOFOLLOW`
- `signal`: every signal outside the C standard's (`SIGKILL`, `SIGPIPE`, `SIGCHLD`, `SIGUSR1`, …)
- `stdlib`: `realpath`, `setenv`, `unsetenv`, `rand_r`, `aligned_alloc`; `string`: `strndup`, `strcasecmp`, `strncasecmp`, `memset_s`; `time`: `localtime_r`; `math`: `gamma`, `gammaf`, `gammal`; `errno`: `ESTALE`, `EMULTIHOP`; `assert`: `__assert_fail`, `__assert`
- `dirent` and `sys/mman`: the whole header; this is C's own "file not found" or "unknown type name", not E0638

Names no supported platform has: `stdatomic`'s `atomic_load_ptr`, `atomic_store_ptr`, `atomic_exchange_ptr`, `atomic_compare_exchange_strong_ptr` and `atomic_compare_exchange_weak_ptr`, `assert`'s `_Static_assert_fail`. `stdio`'s `gets` left C in C11 and neither glibc nor Microsoft declares it. The `*_s` functions of `string`, `stdlib` and `time` are C11's optional Annex K, which glibc does not have; Microsoft's `localtime_s` and `gmtime_s` take their parameters in the other order, and there E0638's text is right.

## Root cause

`_run_c_compiler` in `src/cli.yo` maps every error inside a checker to one headline. C's sentence tells a missing name ("call to undeclared function", "use of undeclared identifier", "implicit declaration of function") from a wrong type, and the driver does not read it.

## Fix direction

Give a missing name its own headline and help: "`<unistd.h>` has no `getppid` for x86_64-pc-windows-msvc", with a help that names the platform condition to write. Point a second label at the use when the declaration is in another file. Remove the names no platform has from `std/libc`.

## Test

A CLI case beside `compile-a-c-include-declaration-that-disagrees-with-its-header-is-e0638`: the program above.
