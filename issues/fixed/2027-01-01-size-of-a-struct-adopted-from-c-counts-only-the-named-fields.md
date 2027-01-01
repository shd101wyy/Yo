# The size of a struct adopted from C counts only the fields that the Yo text names

**Severity:** S1: a heap buffer overflow in code without `unsafe`.

- Filed: 2027-01-01, found by the prover's third reader.
- Status: fixed in v0.2.100. Releases to v0.2.99 have it, with both backends.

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

## Root cause

An adopted struct is laid out by its header (docs/en-US/FFI.md, "Limits"). `size_of` and `align_of` (src/evaluator/builtins/sizeof.yo) compute its layout from the fields of the Yo declaration, and nothing compares the number with C's `sizeof`.

## Fix

`get_size_of_type` and `get_alignment_of_type` have no number for an adopted type, as they have none for a C `int`. What needs the size then reads C's own `sizeof`, and the LLVM backend reads what its probe of the headers says: the path of every struct with an `int` field. The program prints `24 20`, and is clean under AddressSanitizer.

The evaluator learns of the adoption at the `c_include`. Where a function above it has the size as a number already, the `c_include` is refused with E0638.

The rule and its reasons: `plans/reference/C_INCLUDE_EXTERN_MODULE_VALUE.md`, §7. Test: the CLI case `a-headers-type-has-the-size-that-c-says`.
