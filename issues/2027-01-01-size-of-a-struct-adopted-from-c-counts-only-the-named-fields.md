# The size of a struct adopted from C counts only the fields that the Yo text names

**Severity:** S1: a heap buffer overflow in code without `unsafe`.

- Filed: 2027-01-01, found by the prover's third reader.
- Status: open, planned for v0.2.100. In v0.2.98 as well, and in v0.2.99, with both backends.

## Reproducer

`big.h`:

```c
#include <stdint.h>
typedef struct { uint32_t a; uint64_t b; uint64_t c; } Big;
```

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
Big :: struct(a : u32);
c_include("\"big.h\"", Big : Type);
main :: (fn() -> unit)({
  mut(l) := ArrayList(Big).new();
  for(u32(0) .. u32(20), i => l.push(Big(a : i)));
  println(`${size_of(Big)} ${l.len()}`);
});
export(main);
```

`size_of(Big)` is 4, and the C struct has 24 bytes. The list allocates 4 bytes for each element and writes 24: `yo compile fixme.yo --cflags "-I." --sanitize address` ends with a heap-buffer-overflow.

## Workaround

Name every field of the C struct, `Big :: struct(a : u32, b : u64, c : u64)`: the sizes agree, and the program is clean under AddressSanitizer. A field that is an array cannot be built that way through C (`issues/2026-12-18-an-array-field-of-an-adopted-c-struct-cannot-be-read.md`). Such a struct is used behind a pointer that C allocates: declare it as an opaque type, without a Yo `struct`.

## Root cause

An adopted struct is laid out by its header (docs/en-US/FFI.md, "Limits"). `size_of` and `align_of` (src/evaluator/builtins/sizeof.yo) compute its layout from the fields of the Yo declaration, and nothing compares the number with C's `sizeof`.

## Fix direction

No number that C does not confirm: C's own `sizeof` and `_Alignof` where the size is used at run time, and a `_Static_assert` where it has to be a compile-time value.
