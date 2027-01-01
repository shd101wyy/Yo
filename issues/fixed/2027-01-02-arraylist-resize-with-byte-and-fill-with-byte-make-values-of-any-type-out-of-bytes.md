# `ArrayList.resize_with_byte` and `fill_with_byte` make values of any type out of bytes

**Severity:** S1: a program without `unsafe` reads and frees through addresses it made out of bytes. In v0.2.99 as well.

**Status: FIXED** in v0.2.100 (2027-01-02). Found 2027-01-01 by the independent reader of the borrow checker (programs S03, S04, S05).

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
{ ArrayList } :: import("std/collections/array-list");
main :: (fn() -> unit)({
  mut(l) := ArrayList(String).new();
  l.resize_with_byte(usize(2), int(65));
  println(l(usize(0)).len());
});
export(main);
```

```text
ERROR: AddressSanitizer: SEGV on unknown address
```

`ArrayList(&i32)` with `resize_with_byte` and `ArrayList(Box(i32))` with `fill_with_byte` end the same way.

## Root cause

Both methods were in the `impl` over every `T` and wrote the bytes with `memset`. That a repeated byte is a value of `T` was only asked for in the doc comment ("only sound for a plain-data `T`"). No trait says it: `TrivialDrop` and `Copy` hold for `&i32`, for `bool` (only 0 and 1 are values) and for enums.

## Fix

Both are methods of `ArrayList(u8)` alone, where every byte is a value. Every caller outside std and `src/` that we know (the README's example projects) has an `ArrayList(u8)`. Another element type is E0610, "No method", and is written with a value: `l.resize(n, &i32(0))`, `l.fill(&false)`. std's regex VM (lists of `bool` and `usize`) and the compiler's test runner (`i32`, `u64`) are written so now.

Test: `tests/collections/array-list.test.yo`, "fill_with_byte and resize_with_byte are ArrayList(u8)'s alone".
