# A WebAssembly program has a stack of 64 KiB

**Severity:** S2: a program that runs on every other target ends in a trap. Nothing says that the stack was used up.

**Found:** 2027-01-01, with the nesting limit of std's parsers.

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

VERDICTS-140 (`VERDICTS-140.wasip1-driver`, v0.3.1) links WebAssembly itself, with 1 MiB and `--stack-first`. With `--cflags "-sSTACK_SIZE=1048576"` 128 levels
of JSON, TOML and regex groups pass today, with and without optimization. Close this issue with that driver, and take `SkipWasm` off the cases of
`tests/encoding/parse-depth.test.yo` that need no thread.
