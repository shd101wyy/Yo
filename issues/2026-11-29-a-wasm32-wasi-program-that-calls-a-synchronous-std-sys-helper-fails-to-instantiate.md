# A wasm32-wasi program that calls a synchronous `std/sys` helper fails to instantiate

**Severity:** S3 — a platform gap with a workaround. A `wasm32-wasip1` program that calls one of 15 synchronous `std/sys` wrappers (`pipe`, `dup2`, `readlink`, `access`, `utime`, `statfs`, …) builds and then fails to start under wasmtime with `unknown import: env::__syscall_*`. A program that keeps to the `Io` operations is not affected.

- Filed 2026-11-29 (lane wasi2, v0.2.81 campaign) after `fix/develop-io-wasi-2`, which closed the `IoVTable` half of the same failure: `issues/fixed/2026-11-29-wasm32-wasi-io-programs-fail-to-instantiate.md`.
- Reproduced with a tree binary of `fix/develop-io-wasi-2` at 7ab6b2925, Emscripten 6.0.6 and wasmtime 47.0.3 (the versions `.github/workflows/test.yml` pins for `test-wasm32_wasi`), and with the nix shell's Emscripten 4.0.12.

The reproducer is `issues/repros/2026-11-29-a-wasm32-wasi-program-that-calls-a-synchronous-std-sys-helper-fails-to-instantiate-pipe.yo`.

## Reproducer

```yo
pragma(Pragma.AllowUnsafe);
{ println } :: import("std/fmt");
pipe_io :: import("std/sys/pipe");
main :: (fn() -> unit)({
  mut(pipefd_uninit) := MaybeUninit(Array(i32, usize(2))).new();
  pipefd := (*i32)(pipefd_uninit.as_ptr());
  pr := pipe_io.pipe(pipefd);
  println(`pipe = ${pr}`);
});
export(main);
```

The output name must not carry an extension: emcc picks its output format from it, and `-o /tmp/r.out` yields JS glue instead of the standalone module.

```bash
yo compile issues/repros/2026-11-29-a-wasm32-wasi-program-that-calls-a-synchronous-std-sys-helper-fails-to-instantiate-pipe.yo --target wasm32-wasip1 -o /tmp/r
wasmtime /tmp/r.wasm
```

```text
Error: failed to run main module `/tmp/r.wasm`

Caused by:
    0: failed to instantiate "/tmp/r.wasm"
    1: unknown import: `env::__syscall_pipe2` has not been defined
```

## Which wrappers

Each row is a program that calls only that wrapper, built for `wasm32-wasip1`. The import columns list the module's imports other than `wasi_snapshot_preview1::*`; such a program does not instantiate.

Emitted by `generate_platform_sys_runtime_wasm` (`src/codegen/async/runtime-io-wasm.yo`):

| Wrapper                       | Helper                    | libc calls                   | Emscripten 6.0.6                                     | Emscripten 4.0.12       |
| ----------------------------- | ------------------------- | ---------------------------- | ---------------------------------------------------- | ----------------------- |
| `pipe` (`std/sys/pipe`)       | `__yo_sync_pipe`          | `pipe`                       | `env::__syscall_pipe2`                               | `env::__syscall_pipe`   |
| `dup2` (`std/sys/pipe`)       | `__yo_sync_dup2`          | `dup2`                       | `env::__syscall_dup3`                                | same                    |
| `readlink` (`std/sys/dir`)    | `__yo_sync_readlinkat`    | `readlink`, `readlinkat`     | `env::__syscall_readlinkat`                          | same                    |
| `fchmod` (`std/sys/perm`)     | `__yo_sync_fchmod`        | `fchmod`                     | `env::__syscall_fchmod`, `env::__syscall_chmod`      | same                    |
| `chmodat` (`std/sys/perm`)    | `__yo_sync_fchmodat`      | `chmod`, `fchmodat`          | `env::__syscall_chmod`, `env::__syscall_fchmodat2`   | same                    |
| `fchown` (`std/sys/perm`)     | `__yo_sync_fchown`        | `fchown`                     | `env::__syscall_fchown32`                            | same                    |
| `chownat` (`std/sys/perm`)    | `__yo_sync_fchownat`      | `lchown`, `chown`, `fchownat` | `env::__syscall_fchownat`                            | same                    |
| `fallocate` (`std/sys/fallocate`) | `__yo_sync_fallocate`  | `fstat`, `ftruncate`         | `env::__syscall_ftruncate64`                         | same                    |
| `umask` (`std/sys/umask`)     | `__yo_sync_umask`         | `umask`                      | `env::__syscall_umask`                               | none                    |

Emitted by the POSIX block of `generate_platform_sys_runtime` (`src/codegen/async/runtime-io-common.yo`), which every non-Windows target gets, WASI included:

| Wrapper                             | Helper                                        | libc calls              | Emscripten 6.0.6 and 4.0.12                             |
| ----------------------------------- | --------------------------------------------- | ----------------------- | ------------------------------------------------------- |
| `access` (`std/sys/perm`)           | `__yo_sync_access`                            | `access`, `faccessat`   | `env::__syscall_faccessat`                              |
| `utime`, `lutime` (`std/sys/time`)  | `__yo_sync_utime`, `__yo_sync_lutime`         | `utimensat`             | `env::__syscall_utimensat`                              |
| `futime` (`std/sys/time`)           | `__yo_sync_futime`                            | `futimens`              | `env::__syscall_utimensat`                              |
| `realpath` (`std/sys/path`)         | `__yo_sync_realpath`                          | `realpath`              | `env::__syscall_getcwd`, `env::__syscall_readlinkat`    |
| `statfs` (`std/sys/statfs`)         | `__yo_sync_statfs`                            | `statvfs`               | `env::__syscall_statfs64`                               |

The other synchronous wrappers bring no `env::` import under either release: `open_sync`, `close_sync`, `file_size`, `write_sync`, `fstat`, `dup`, `getfl`, `setfl`, `getfd`, `setfd`, `readv`, `writev`, `preadv`, `pwritev`, `lseek`, `uname`, `gethostname`, `copyfile`, `sendfile`, `mkdtemp` and `mkstemp`.

## Root cause

- The synchronous helpers are `static` C functions, so the C compiler drops the ones a program does not call. An `Io` program that never calls them imports nothing from `env`, which is what the earlier fix established. A program that calls one pulls that helper's libc call in.
- Both emitters write real POSIX calls for WASI. `generate_platform_sys_runtime_wasm` is documented as running "over Emscripten POSIX" and takes no `TargetInfo`, so it cannot tell standalone WASI from Emscripten. The shared POSIX block is emitted before the per-platform helpers, for every non-Windows target.
- The WASI build is emcc with `-sSTANDALONE_WASM`. A libc call with no WASI preview1 counterpart stays an `__syscall_*` symbol that the standalone libc does not define, and the linker turns it into an import from module `env`. No WASI runtime provides that module.
- `__YO_WASI_STANDALONE` covers only the async half, and is defined after the synchronous helpers are in the output: `generate_async_runtime_io_wasm` emits the `#define` (`runtime-io-wasm.yo:366`).

Which libc calls are mapped depends on the Emscripten release. `umask` is mapped by 4.0.12 and not by 6.0.6, and `pipe` is `__syscall_pipe` on one and `__syscall_pipe2` on the other. A per-call stub list would break again on the next toolchain update, for the reason recorded in the fixed issue above.

## Workaround

Keep to the `Io` operations. Under `__YO_WASI_STANDALONE` they call preview1 or resolve to `-ENOSYS`, and never import from `env`.

The test suite keeps its callers off the WASI leg: 20 language test files carry `pragma(Pragma.SkipWasm32Wasi); // Emscripten syscalls (__syscall_*) not available in standalone WASI`.

## Fix

Not done. Under `__YO_WASI_STANDALONE` each helper in the two tables returns `-ENOSYS` without the libc call, as the async operations do. preview1 could back two of them for real: `futime` through `fd_filestat_set_times`, and `fallocate`'s default mode through `fd_filestat_set_size`. The rest take a path, which preview1 resolves only against a preopened directory the standalone libc does not keep, or have no preview1 call at all.

The target has to reach both synchronous emitters, or the `__YO_WASI_STANDALONE` define has to precede them. `tests/sys/wasi-unsupported-ops.test.yo` is where a regression test for the wrappers above belongs.
