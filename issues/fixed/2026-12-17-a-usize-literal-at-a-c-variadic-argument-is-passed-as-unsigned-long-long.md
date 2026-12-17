# A `usize` literal at a C variadic argument is passed as `unsigned long long`

**Severity:** S2. A program that checks and compiles prints the wrong thing with no diagnostic on every 32-bit
target (wasm32-wasip1, emscripten): C's `...` reads `%zu` as a 32-bit `size_t`, the argument is 64 bits, so the
conversion reads half of it and every later conversion reads the wrong slot.

- Filed: 2026-12-17 by lane v90-wasmva, from develop's battery on `2849db18a`: `test-wasm32_wasi shard 1/2` and
  `test-wasm32_emscripten shard 1/2` both failed `tests/extern-unsafe-wrap.test.yo`, "a string literal at a C
  variadic argument is the C string" (added by #2500).
- Status: fixed 2026-12-17 by lane v90-wasmva (branch `fix/v90-wasm-variadic-literal`).

## Reproducer

```yo
pragma(Pragma.AllowUnsafe);
{ assert } :: import("std/assert");
{ snprintf } :: import("std/libc/stdio");
main :: (fn() -> unit)({
  mut(buf) := Array(u8, 32).fill(u8(0));
  _ := unsafe(snprintf((*char)(addr_of(buf(usize(0)))), usize(32), "%s %zu|%s", "lit", usize(7), ""));
  assert(buf(usize(4)) == u8(55), "the %zu after the literal reads 7");
});
export(main);
```

```text
$ yo test tests/extern-unsafe-wrap.test.yo --target wasm32-wasip1 --test-name-pattern "C variadic"
  ✗ a string literal at a C variadic argument is the C string
    Test failed with exit code 34304
    the %zu after the literal reads 7, not the literal's length (at tests/extern-unsafe-wrap.test.yo:99:3)
    Error: failed to run main module `tests/.yo_selftest_batch_985457_1_0.wasm`
    ...
    wasm trap: wasm `unreachable` instruction executed
```

With `--c-compiler emcc` the same assertion fails (`exit code 256`, `Aborted()`). On x86_64 it passes. The buffer
each target writes, for this call and for `snprintf("%zu|%zd|%zu|%d", usize(9), isize(-2), usize(4) + n, i32(5))`
with `n := usize(3)` (a stage 1 of develop `596e4d2c8`, run with node, wasmtime, natively):

```text
emcc:          [lit 0|]  [9|0|4294967294|-1]
wasm32-wasip1: [lit 0|]  [9|0|4294967294|-1]
x86_64:        [lit 7|]  [9|-2|7|5]
```

## Root cause

The string literal was already the C string (#2500's fix holds on wasm32 too); the `usize(7)` after it was not
`size_t`. The emitted call is the same on both targets:

```c
snprintf(..., 32ULL, "%s %zu|%s", "lit", 7ULL, "");
```

`generate_comptime_value` spells a `usize` constant with the `ULL` suffix (`_int_suffix`,
`src/codegen/exprs/comptime-value.yo`); C11 has no `size_t` literal suffix. At a prototyped parameter the C compiler
converts `7ULL` to the parameter's type, but a `...` slot has no prototype: the argument keeps its own type,
`unsigned long long`, 64 bits. On x86_64 `size_t` is 64 bits too, so nothing shows. On wasm32 `size_t` is 32 bits,
and the wasm32 `va_list` lays each argument out at its own alignment: `"lit"` at offset 0, `7ULL` at offset 8. The
`%zu` read the 4 bytes at offset 4 (padding) and the final `%s` read the low word of `7ULL`, the pointer 7. The buffer
held `lit 0|` (six bytes, so the `strlen` check passed) with `0` at index 4.

The same holds for any `usize`/`isize` expression whose C spelling has a literal operand (`usize(4) + n` is
`4ULL + n`, also `unsigned long long`), and for an `isize` (`LL`, where `intptr_t` is 32 bits).

## Fix

`generate_other_function_call` (`src/codegen/exprs/other-fn-call.yo`): for an extern callee with a variadic tail,
`_variadic_args_as_declared` casts each integer argument in a `...` slot to its Yo type's C type
(`((size_t)(7ULL))`), so the slot reads exactly the C value the Yo type names. Fixed parameters are untouched: their
prototype converts.

## Test

`tests/extern-unsafe-wrap.test.yo`, "a usize or isize at a C variadic argument is passed as its C type":
`snprintf("%zu|%zd|%zu|%d", usize(9), isize(-2), usize(4) + n, i32(5))` yields `9|-2|7|5`. Before the fix it failed
on wasm32-wasip1 (with the existing "a string literal at a C variadic argument" test); the whole file passes there
after. Both pass on x86_64 before and after. Locally the emscripten 4.0.12 build does not forward the environment to a
test batch (`YO_TEST_INDEX is not set`, every test), so emscripten is shown by the standalone program above, which
prints `[lit 7|] [9|-2|7|5]` on all three targets after the fix; CI's emscripten leg runs the test file.
