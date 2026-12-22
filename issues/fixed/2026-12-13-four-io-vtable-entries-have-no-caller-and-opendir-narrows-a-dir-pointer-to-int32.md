# Four `IoVTable` entries have no caller, and `opendir` narrows a `DIR*` to `int32_t`

**Severity:** S3 — internal cleanliness: dead runtime code behind the public `Io` interface (no caller anywhere in the tree), and one of the four entries cannot work on a 64-bit target because it truncates a `DIR*` into the io cell's `int32_t` result.

- Status (2026-12-18): **fixed** by AFA-9 Generation C (`v0292/afa9c`): the 16 runtime functions and IOCP's `__yo_win_opendir_state_t` are deleted, `native_io_entry_c_name` maps none of the four labels, and `tests/internal/io-native-runtime.test.yo` asserts both (the four labels name no entry; no backend emits `__yo_async_<label>_start` for them or any other operation). The test fails on the base, whose runtimes still emit `__yo_async_opendir_start`.
- Status (2026-12-16): half fixed by AFA-9 Generation B (`v0291/afa9-gen-b`): the prelude's four fields are deleted, so no Yo code can reach the entries or the truncation any more (`io.vtable.*.opendir` is an unknown field).
- Filed: 2026-12-13. Found by the AFA-9 design lane while probing (VERDICTS-119, "Found while probing", item 3, F12); the census re-run and the truncation reproduced for this doc on develop `cf636d473` (a stage-1 binary of that commit built by the v0.2.87 seed).

## Symptom

A census first: `git grep -E '\b(scandir|opendir|readdir|closedir)\b' -- std src tests scripts docs` hits only

- the prelude's `IoVTable` declaration (`std/prelude.yo:13988-13991`):

  ```yo ignore
  scandir : (fn(ctx : ?*void, dirfd : i32, path : *u8) -> IoFuture),
  opendir : (fn(ctx : ?*void, path : *u8) -> IoFuture),
  readdir : (fn(ctx : ?*void, dir : *u8, entries : *u8, max_entries : usize) -> IoFuture),
  closedir : (fn(ctx : ?*void, dir : *u8) -> IoFuture),
  ```

- the native fill's whitelist (`src/codegen/async/runtime-core.yo:2160-2161`, the `__yo_async_<label>_start` arm of `native_io_entry_c_name`);
- the runtimes: `src/codegen/async/runtime-io-common.yo:721`, `:742`, `:757`, `:779` (Linux and macOS), `src/codegen/async/runtime-io-wasm.yo:919-933` (the WASI-standalone arm, `-ENOSYS`) and `:939-963` (the other arm), `src/codegen/async/runtime-io-windows.yo:4838`, `:4880`, `:4932`, `:4965` plus the `__yo_win_opendir_state_t` registry at `:4830-4836` — 16 functions in all;
- `std/libc/dirent.yo`'s own `c_include("<dirent.h>", ...)` bindings of the C functions of the same names — a module whose header comment says it is "currently unused: nothing in the tree imports it";
- prose and comments (`docs/en-US/STD_SYS_MODULE.md` and `docs/zh-CN/STD_SYS_MODULE.md` name `std/fs`'s `getdents`/`readdir` emulation, not these table entries; the "readdir-order lesson" comments in `src/build-runner.yo:1205`, `src/cli.yo:679`, `:863`, `src/lsp/completion.yo:861`, `std/fs/dir.yo:80`, `tests/fs/dir.test.yo:241`) and `tests/internal/io-native-runtime.test.yo:51`'s label list.

No `.vtable.*.scandir(`, `.opendir(`, `.readdir(` or `.closedir(` call exists. std's directory listing goes through `getdents` plus the `__yo_dirent_*` accessors (`std/sys/dir.yo:110-111`, `std/fs/dir.yo`'s `read_dir`), and `std/libc/dirent.yo`'s header states why: "a blocking `readdir` cannot be driven from the event loop".

Second, the latent 64-bit defect (`src/codegen/async/runtime-io-common.yo:750-751`, the Linux and macOS runtimes):

```c
DIR* dir = opendir(path);
future->result = dir ? (int32_t)(intptr_t)dir : -errno;
```

`future->result` is the io cell's `int32_t`. `readdir` and `closedir` take the handle back as `void* dir` and cast `(DIR*)dir` (`:768`, `:787`), so a caller must widen the `int32_t` to a pointer — impossible whenever the `DIR*` has bits above bit 31, which is every libc allocation on a 64-bit target. The non-standalone wasm twin narrows the same way (`src/codegen/async/runtime-io-wasm.yo:950-951`).

## Reproducer (the truncation is observable)

```yo
pragma(Pragma.AllowUnsafe);
{ println } :: import("std/fmt");
main :: (fn(io : Io) -> unit)({
  dir_fut := io.vtable.*.opendir(io.ctx, ".");
  dir := io.await(dir_fut);
  println(`${dir}`);
});
export(main);
```

Compiles and runs (x86_64 Linux, the develop compiler):

```text
$ ./tmp/afa9-opendir-bin
1342180288
```

`1342180288` is `0x50000BC0` — the low 32 bits of the `DIR*`, which is what a caller would have to hand back to `readdir`/`closedir`. A C control in the same shell shows real handles carry the upper bits:

```text
$ clang -O2 afa9-dirptr.c -o afa9-dirptr && ./afa9-dirptr
0x5555555592a0 0x5555555612e0
```

(`afa9-dirptr.c` is `DIR* a = opendir("."); DIR* b = opendir(".."); printf("%p %p\n", ...)`.) Those 47-bit addresses truncated through the same cast give `0x555592a0` and `0x55612e0` — handles that belong to no `DIR`. The repro's `0x50000BC0` and the control's addresses differ because they are different processes with different heaps; the point is the upper bits, which both layouts have.

## Root cause

Not a regression but an unreached corner. The four entries were declared in `IoVTable`, whitelisted in the fill and implemented on every runtime (16 functions), while std's directory path settled on `getdents` with the `__yo_dirent_*` accessors decoding the buffer; nothing deleted the entries when no caller arrived. The `int32_t` narrowing is the cell's `result` field doing fd-returning duty for a pointer-returning operation: `opendir`'s handle is forced through a slot sized for an fd, and the design has no way back.

## Fix direction

Delete the four, as VERDICTS-119 adopted (Q9-2 (a), "delete the four caller-less entries"): the prelude's four fields in AFA-9's Generation B, the 16 runtime functions, the fill's four labels and the four names in `tests/internal/io-native-runtime.test.yo`'s `NATIVE_IO_LABELS` in Generation C (VERDICTS-119 (the coordinator's copy, 2026-12-13); the verdict is not in `plans/verdicts/` yet). Until they are deleted they sit in a table that EX-3's `IoOps` would carry as four members, and the truncation is one `AllowUnsafe` pragma away from any user who tries them. Repairing them instead (a pointer-sized handle out of the cell) would write code nothing can reach.
