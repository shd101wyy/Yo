# A WebAssembly program has a stack of 64 KiB

**Severity:** S2: a program that runs on every other target ends in a trap. Nothing says that the stack was used up.

**Found:** 2027-01-01, with the nesting limit of std's parsers.

**Status:** fixed in v0.2.100.

## Reproducer

```yo
{ println } :: import("std/fmt");
json :: import("std/encoding/json");

main :: (fn() -> unit)({
  println(`${json.parse("[[[[[[[[[[[[[[[[1]]]]]]]]]]]]]]]]").is_ok()}`);
});
export(main);
```

Built with `--target wasm32-wasip1` and run with wasmtime, without optimization: `memory fault at wasm address 0xfffff470 … out of bounds memory access`.
Expected `true`. With `--optimize 2` JSON and TOML parse 64 levels, and a regex with
groups 64 deep ends in the trap.

## Cause

`yo` gives `emcc` no stack size, and Emscripten's default is 64 KiB (`-sSTACK_SIZE`). A level of `json.parse` takes 4.9 KB without optimization.

## Fix

`yo` passes `-sSTACK_SIZE=1048576`, the 1 MiB that Rust gives and that VERDICTS-140 decided for the driver of v0.3.1, in front of the words of `--cflags`, so
that a size written there still wins. The stack of a thread has the same size (`DEFAULT_PTHREAD_STACK_SIZE` is 0, which means `STACK_SIZE`).

Tests: `tests/cli-cases/a-webassembly-program-has-a-stack-of-1-mib`; `tests/fixtures/deep-nesting.yo`, which CI builds without optimization and runs on both
WebAssembly targets; `tests/encoding/parse-depth.test.yo`, which now runs there too.
