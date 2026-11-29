# Every wasm32-wasi program that uses an `Io` fails to instantiate

**Severity:** S1 — every `wasm32-wasip1` program that uses an `Io` builds and then fails to start under wasmtime (`unknown import: env::__syscall_ftruncate64`). That covers every program with an `io.await`, and it turned develop's test-wasm32_wasi shards red.

**Status:** fixed (`fix/develop-io-wasi`, then `fix/develop-io-wasi-2` for the second cause).

## Reproducer

```yo
{ sleep } :: import("std/sys/timer");
{ println } :: import("std/fmt");
main :: (fn(io : Io) -> unit)({
  io.await(sleep(u64(1), io), io);
  println("ok");
});
export(main);
```

```bash
yo compile tmp/fixme.yo --target wasm32-wasip1 -o tmp/fixme && wasmtime tmp/fixme.wasm
```

```text
Error: failed to run main module `tmp/fixme.wasm`

Caused by:
    0: failed to instantiate "tmp/fixme.wasm"
    1: unknown import: `env::__syscall_ftruncate64` has not been defined
```

The module's imports besides `wasi_snapshot_preview1::*` were:

- `env::__syscall_ftruncate64`
- `env::__syscall_getdents64`
- `env::__syscall_renameat`
- `env::__syscall_rmdir`
- `env::__syscall_symlinkat`
- `env::__syscall_unlinkat`

On develop the failures were `tests/async-assign-await` ("await re-assigned into an existing var runs its cond branch") and `tests/async-await` ("io.await and io.spawn consume a named future"), in run 46159889164 at 76eca01b7.

## Root cause

IO-1b (#2143) made `Io` a value `{ ctx, vtable : *IoVTable }`. The native table `__yo_io_native_vtable` is initialized with a wrapper for every operation, and each wrapper calls its `__yo_async_<op>_start` entry. So every program that uses an `Io` now links every operation. Before IO-1b a program referenced only the operations it called.

The WASI build is emcc with `-sSTANDALONE_WASM`. The wasm runtime (`src/codegen/async/runtime-io-wasm.yo`) implements the file operations with real POSIX calls. Emscripten's standalone libc maps most of them onto WASI preview1, but the following have no mapping, so each becomes an `env::__syscall_*` import that no WASI runtime provides:

- `ftruncate`
- `unlink`, `rmdir`, `unlinkat`
- `rename`, `renameat`
- `symlink`, `symlinkat`
- `readdir`, which is behind the `readdir` and `getdents` operations

Programs that called these operations already failed the same way before IO-1b, which is why `tests/fs/*` carry `pragma(Pragma.SkipWasm32Wasi)`. IO-1b made every `Io` program reference them.

## Second cause: the mapped set depends on the Emscripten release

The first fix (#2153) stubbed the six calls that Emscripten 4.0.12 left unmapped. CI's WASI leg pins Emscripten 6.0.6 (`mymindstorm/setup-emsdk` in `.github/workflows/test.yml`), and that release also leaves `linkat` unmapped. So develop at 0c55f5b6c still failed both wasm32-wasi shards (run 46187661688), on the same two tests:

```text
Error: failed to run main module `tmp/old.wasm`

Caused by:
    0: failed to instantiate "tmp/old.wasm"
    1: unknown import: `env::__syscall_linkat` has not been defined
```

Reproduced locally with emcc 6.0.6 and wasmtime 47.0.3, the versions CI pins, on the #2153 binary. Under Emscripten 4.0.12 the same module had no `env::` import.

A per-call stub list depends on which calls a given release maps, so a toolchain update can bring an import back. Emscripten's `-sSTANDALONE_WASM` libc also does not reach the host for most of the remaining calls. Its `system/lib/standalone/standalone.c` defines `__syscall_openat` as "the standard streams, else `-EPERM`", and `fstat`, `stat`, `lstat`, `newfstatat`, `mkdirat`, `fcntl` and `dup` as `-ENOSYS`.

## Fix

On standalone WASI the runtime defines `__YO_WASI_STANDALONE`. Under it, the set of operations is derived from WASI preview1 and not from libc:

- The file-descriptor operations call their preview1 imports directly through `<wasi/api.h>`, which declares each one with `import_module("wasi_snapshot_preview1")`:
  - `read` → `fd_pread` (regular file at an offset) or `fd_read`;
  - `write` → `fd_pwrite` (regular file, not append) or `fd_write`;
  - `close` → `fd_close`, `fsync` → `fd_sync`, `fdatasync` → `fd_datasync`;
  - `ftruncate` → `fd_filestat_set_size`.
- Every operation that takes a path or a directory stream returns `-ENOSYS`: `openat`, `statx`, `mkdirat`, `unlinkat`, `renameat`, `symlinkat`, `linkat`, `scandir`, `opendir`, `readdir`, `closedir` and `getdents`. Preview1 resolves a path only against a preopened directory, and the standalone libc keeps no preopen table.

No libc file call is left in the WASI arm. A WASI `Io` program imports only `wasi_snapshot_preview1::*` under both Emscripten 4.0.12 and 6.0.6. The Emscripten target keeps the libc calls.

The synchronous helpers are outside that arm and still call libc. A WASI program that calls one of them fails to instantiate the same way: `issues/2026-11-29-a-wasm32-wasi-program-that-calls-a-synchronous-std-sys-helper-fails-to-instantiate.md` (open).

`docs/{en-US,zh-CN}/WASM.md` say which operations reach the host under WASI. They previously said that open, stat and `mkdir` work there, and that was false.

## Test

`tests/sys/wasi-unsupported-ops.test.yo` runs on `--target wasm32-wasip1`; on other platforms its bodies are empty. Built with Emscripten 6.0.6 before the second fix, it failed with the instantiate error above. After the fix it checks two things:

- each path operation resolves to `-ENOSYS`;
- each file-descriptor operation on an unused descriptor resolves to preview1's `-EBADF`, and `ftruncate` to a negative length to `-EINVAL`.
