# Every wasm32-wasi program that uses an `Io` fails to instantiate

**Severity:** S1 — every `wasm32-wasip1` program that uses an `Io` builds and then fails to start under wasmtime (`unknown import: env::__syscall_ftruncate64`). That covers every program with an `io.await`, and it turned develop's test-wasm32_wasi shards red.

**Status:** fixed (`fix/develop-io-wasi`).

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

## Fix

On standalone WASI the runtime defines `__YO_WASI_STANDALONE`. Under it, the `ftruncate`, `unlinkat`, `renameat`, `symlinkat`, `readdir` and `getdents` entries return `-ENOSYS` without making the libc call. The Emscripten target keeps the real calls. After the fix, a WASI `Io` program imports only `wasi_snapshot_preview1::*`.

`docs/{en-US,zh-CN}/WASM.md` list the operations that are `ENOSYS` under WASI.

## Test

`tests/sys/wasi-unsupported-ops.test.yo`. On `--target wasm32-wasip1` it failed before the fix, with the instantiate error above. After the fix it checks that each of the five operations resolves to `-ENOSYS`. On other platforms its body is empty.
