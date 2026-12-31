# A chunked compile at `-O1` or above passes `-flto=thin` to gcc

**Severity:** S3 — `yo compile --emit-chunks N` with an optimization level and gcc as the C compiler (what `cc` is on most Linux distributions) fails with `cc1: error: unrecognized argument to '-flto=' option: 'thin'`; `--no-chunk-lto` or clang works around it.

**Fixed (2026-12-31):** the same fault as `issues/fixed/2026-12-20-a-chunked-build-at-o1-or-above-passes-flto-thin-to-gcc.md`, repaired there: the LTO flag follows the C compiler's family.

- Filed: 2026-11-29. Found while gating SPEC_AND_PROOF PR 1b: the cli case `compile-emit-chunks` failed in the gate's environment, where `cc` is gcc 15.2.0, and passed inside `nix develop`, where `cc` is clang.
- Status: open when filed.
- Reproduces on the v0.2.80 seed and on a stage 1 of `196d86540`.
- No duplicate: no doc under `issues/` mentions `flto`.

## Reproducer

`issues/repros/2026-11-29-a-chunked-compile-at-o1-or-above-passes-flto-thin-to-gcc.yo` (the program of `tests/cli-cases/compile-emit-chunks`):

```bash
yo compile issues/repros/2026-11-29-a-chunked-compile-at-o1-or-above-passes-flto-thin-to-gcc.yo --emit-chunks 3 --optimize 2 --c-compiler gcc -o app
```

Expected: rc=0, as it is with `--c-compiler clang`, at `-O0` (no LTO), without `--emit-chunks`, or with `--no-chunk-lto`.

## Output

gcc 15.2.0 (`cc (Ubuntu 15.2.0-16ubuntu1)`), identical on the seed and the stage 1:

```text
Using system allocator
chunks: 3 unit(s), 0 cached, 3 to compile (jobs=8)
cc1: error: unrecognized argument to ‘-flto=’ option: ‘thin’
cc1: error: unrecognized argument to ‘-flto=’ option: ‘thin’
cc1: error: unrecognized argument to ‘-flto=’ option: ‘thin’
yo: error: compile: C compiler failed (exit 1) compiling chunks — see app_chunks_compile.sh
```

## Root cause (first pass)

`src/main.yo`, where the chunked compile assembles its C-compiler command:

```yo
chunk_lto_wanted := ((optimize != "") && (optimize != "0"));
if((emit_chunks >= usize(1)) && chunk_lto_wanted && (!chunk_no_lto && !is_target_wasm(&target)), {
  cmd.arg(String.from("-flto=thin"));
});
```

The flag goes to every C compiler but emcc. gcc has no thin LTO: `-flto=thin` is clang's spelling, gcc takes `-flto` or `-flto=jobserver`. The generated `app_chunks_compile.sh` carries it on each `cc -c` line too. `yo compile --help` documents the implication ("implies -flto=thin") and the opt-out, but nothing chooses the spelling by compiler; the measurement behind the rule (`plans/reference/CHUNKED_C_EMISSION.md`) was made on clang.

## Test

Lands with the fix: the reproducer compiled with `--c-compiler gcc` where gcc is available, expecting rc=0 and no `-flto=thin` in `app_chunks_compile.sh`. Until then `tests/cli-cases/compile-emit-chunks` passes only where `cc` is clang.
