# A Windows-only branch of `tests/fs/fs-convenience.test.yo` kept the removed `IoExn` awaits

**Severity:** S3 — a test defect. The file does not compile on Windows, so `test (windows-latest)` and `test (windows-11-arm)` shard 1/4 fail. With `--bail` those shards also skip every file after it.

- Filed: 2026-12-06 by lane v84-devred. Seen on native.yml run 47533776726 (`wip/v84-devred-combined`, develop 58d0bb2ea's tree), the first run whose Windows legs got past the cross-emit (`issues/fixed/2026-12-05-an-if-whose-compile-time-true-arm-returns-a-result-is-e0617.md`).
- Status: fixed on `fix/v84-devred-4`.

## Symptom

`yo test tests/fs/fs-convenience.test.yo` on Windows (and `--target x86_64-pc-windows-msvc` on Linux):

```text
error: Effect argument does not match the future's effect bundle:
- The future's effect type: Io
- The argument's type      : IoExn
   --> tests/fs/.yo_selftest_batch_7040_37_0.yo:39:534
help: this future reads only an `Io`: pass the `Io` the bundle holds, `e.io`
```

The failing code is the "read_link returns the link target" test's `if(platform == Platform.Windows, { … })` arm. It still awaits `fs_dir.create_dir`, `read_link` and `remove_dir` with the `IoExn` bundle.

## Root cause

E-3b (#2271) made those operations return `Result(_, IoError)` and rewrote every call that the host evaluates. The rest of the file uses the converted shape. On Linux the Windows arm sits behind a compile-time-false condition and is never evaluated, so it was not rewritten, and no Linux gate (check, language suite, hollow sweep) can see it.

## Fix

The arm's four awaits use the file's converted shape: `match(io.await(op, e.io), .Ok(v) => v, .Err(err) => e.exn.throw(dyn(Box.new(err))))`.

## Regression test and sweep

`yo test tests/fs/fs-convenience.test.yo --target x86_64-pc-windows-msvc` on Linux now gets past evaluation. It stops at the C compile, because the local box has no Windows toolchain. On develop it was this evaluator error. The file still passes 16/16 on Linux.

The same cross-target evaluation, run over all 45 language test files that branch on `platform` or `arch`, found nothing else. Targets: `x86_64-pc-windows-msvc`, `aarch64-apple-darwin`, `wasm32-wasip1` and `wasm32-unknown-emscripten`. Every other file either compiled or stopped only at the C or runtime step of the local toolchain.
