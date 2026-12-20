# A chunked build at `-O1` or above fails with gcc as the C compiler: `-flto=thin` is passed whatever the compiler

**Severity:** S2 — a valid build fails on a mainstream toolchain: `yo compile … --optimize 2 --emit-chunks 3` with gcc as the C compiler (`--cc gcc`, or the default `cc` where that is gcc, as on Ubuntu) exits 1 with `C compiler failed (exit 1) compiling chunks`. The same program builds with gcc without chunks, and with `--no-chunk-lto`.

- Filed: 2026-12-20 (the coordinator, gating the `feat/loop-clauses-in-the-head` branch: the CLI case `compile-emit-chunks` failed outside the nix shell, where `cc` is gcc).
- Status: fixed (2026-12-20) — the chunk compile's LTO argument follows the C compiler's family (`_chunk_lto_arg`, `src/cli.yo`).

## Reproducer

`tests/cli-cases/compile-emit-chunks/fixture/main.yo` is enough — any program with a `main`:

```yo
{ String } :: import("std/string");
{ println } :: import("std/fmt");

main :: (fn() -> unit)({
  println(`total=${i64(42).to_string()}`);
});
export(main);
```

On a machine where `cc` is gcc (measured: `cc (Ubuntu 15.2.0-16ubuntu1) 15.2.0`, Linux x86_64, WSL2):

```text
$ yo compile main.yo --optimize 2 --emit-chunks 3 -o app
Using system allocator
chunks: 3 unit(s), 0 cached, 3 to compile (jobs=8)
cc1: error: unrecognized argument to ‘-flto=’ option: ‘thin’
cc1: error: unrecognized argument to ‘-flto=’ option: ‘thin’
cc1: error: unrecognized argument to ‘-flto=’ option: ‘thin’
yo: error: compile: C compiler failed (exit 1) compiling chunks — see app_chunks_compile.sh
```

| The command | With gcc as `cc` |
| --- | --- |
| `compile main.yo --optimize 2 --emit-chunks 3 -o app` | exit 1, the errors above |
| `compile main.yo --emit-chunks 3 -o app0` | exit 0 |
| `compile main.yo --optimize 2 -o app1` | exit 0 |
| `compile main.yo --optimize 2 --emit-chunks 3 --no-chunk-lto -o app` | exit 0 |

Measured 2026-12-20 with develop's own CI-built stage 1 — run [50528759392](https://github.com/shd101wyy/Yo/actions/runs/50528759392)'s `yo-stage1` artifact (`yo 0.2.90`, sha256 `4c83cdf097a705ae…`) on develop `0b66f83e59`. The defect is not the branch's: the branch changes no line of the chunk compile.

## Root cause

`src/cli.yo`, the argument list of each chunk's compile:

```yo
chunk_lto_wanted := ((optimize != "") && (optimize != "0"));
if((emit_chunks >= usize(1)) && chunk_lto_wanted && (!chunk_no_lto && !is_target_wasm(&target)), {
  cmd.arg("-flto=thin");
});
```

The condition reads the optimization level, the chunk count, the opt-out flag and the target; it never reads which C compiler was selected. `-flto=thin` is clang's spelling. gcc's link-time optimization is `-flto` (or `-flto=auto`), and gcc rejects the clang spelling at `-c` time, so every chunk fails before the link. The comment above the condition records why a chunked optimized build wants LTO — the measured 9 MB → 24 MB and 14.2% slower self-build without it — and that measurement is clang's: on gcc the flag never reaches a link.

Inside the nix shell of this repository `cc` is a clang, so the CLI case `compile-emit-chunks` passes there and in CI's cli-cases job; `gcc and clang disagree` is already a known axis (`AGENTS.md`, "Common pitfalls"), and `-Werror=return-type` is kept for the same reason.

## Fix shape

Choose the LTO argument by the selected C compiler's family — clang: `-flto=thin`; gcc: `-flto`; emcc and zig: none, as wasm has today — in the one place the chunk compile's arguments are built. A test with it: the argument list for `--cc gcc` at `--optimize 2 --emit-chunks 3` carries `-flto` and not `-flto=thin`, beside the clang one that carries `-flto=thin`; the CLI case needs no golden change on clang.

## Fix

`src/cli.yo` builds the LTO argument in `_chunk_lto_arg`, which owns the whole gate (chunks wanted, an optimization level above 0, no `--no-chunk-lto`, not wasm) and the family decision: `--cc clang` gets `-flto=thin`, `--cc gcc` gets `-flto`, `--cc zig` and `--cc emcc` get none. For `--cc cc` the family is learned once from `cc --version` (`_cc_probe_lto_family`, cached process-wide; `_cc_version_lto_family` reads the output: "clang" anywhere is clang, "Free Software Foundation" or "GCC" is gcc, because Ubuntu's `cc` never says "gcc") and an unlearnable family passes no flag, so the build behaves like `--no-chunk-lto` instead of gambling a spelling. The probe runs only in the branch that wants LTO, so an unoptimized or unchunked build never pays for it. All three functions carry an `ensures` (the result is exactly one of the flag spellings, or one of the three family constants). The help text (en and zh) and `docs/{en-US,zh-CN}/BUILD_SYSTEM.md` now say "LTO" where they said "ThinLTO" or `-flto=thin`; the `help-compile` golden moved by exactly those three lines.

Test: `tests/internal/chunk-lto-arg.test.yo`, a 27-row argument table (compiler, optimization level, chunk count, `--no-chunk-lto`, target, and the three probed families for `cc`) and a 9-row `--version` table. Measured with the lane's stage 1 (`yo 0.2.90`, built from this branch), the four commands of the table above with the system gcc as `cc` (Ubuntu `cc 15.2.0`, outside nix): all four exit 0, the chunk compile script carries `-flto` three times and no `-flto=thin`, and the program prints `total=42`. Inside nix (clang 21.1.7): `--cc clang`, the default compiler and `--cc cc` with `cc` a clang all carry `-flto=thin` (three chunk compiles each), `--cc gcc` carries `-flto`, `--no-chunk-lto` and a build without `--optimize` carry none; every build runs `total=42`.
