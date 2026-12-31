# An enum with a discriminant no `int` holds is sized with a 4-byte tag: a heap overflow from safe code

**Severity:** S1. `size_of` of such an enum is smaller than its C object, so `Box.new`, `ArrayList.push` and every
other allocation of one is short and the store writes past it. No `unsafe` is involved.

- Filed and fixed: 2026-12-25 by the LLVM layout lane, found while writing the layout engine (`src/layout/`).
- Regression test: `tests/enum-wide-discriminant.test.yo` (fails on develop `996e1a06e8`), and `tag_kind` in
  `tests/internal/layout.test.yo`.

## Reproducer

```yo
{ println } :: import("std/fmt");
Code :: enum(Small(x : u8) = 1, Large = 5000000000);
main :: (fn() -> unit)({
  b := Box.new(Code.Small(x : u8(7)));
  n := match(&b.*, .Small(x) => x.*, .Large => u8(0));
  println(`${n} ${size_of(Code)}`);
});
export(main);
```

```text
$ yo compile repro.yo --sanitize address -o repro && ./repro
==1968969==ERROR: AddressSanitizer: heap-buffer-overflow on address 0x7080d5de0018
WRITE of size 16 at 0x7080d5de0018 thread T1
0x7080d5de0018 is located 0 bytes after 8-byte region [0x7080d5de0010,0x7080d5de0018)
```

## Root cause

A discriminant is an `i64`, and the backend prints it as a C enumerator. clang and gcc give a C `enum` the type
`unsigned int`, or `int` when a value is negative, and widen it to an 8-byte type when that does not hold every value.
The evaluator's model (`get_size_of_type`, `get_alignment_of_type`, `src/types/utils.yo`) had a constant 4-byte tag, so
`Code` was 8 bytes to `size_of` and 16 in C, and a fieldless enum 4 against 8.

The MSVC ABI keeps every enum an `int`, so there the model was right. Measured with clang 21, `sizeof(enum { A = 1, B =
5000000000 })`: 8 on Linux, macOS, FreeBSD, MinGW and wasm32; 4 on `x86_64-pc-windows-msvc`.

## Fix

`enum_tag_bytes` (`src/types/utils.yo`) answers 4 or 8 from the discriminants and the target, and the size and the
alignment read it. The layout engine's `tag_kind` reads the same predicate, `enum_tag_is_wide`.

## Left open

On the MSVC ABI the C compiler truncates the enumerator to 32 bits, so two discriminants that agree in their low 32
bits would be one tag: `issues/fixed/2026-12-25-a-discriminant-above-u32-is-truncated-on-the-msvc-abi.md`.
