# Two allocator tests take a field one byte into a local struct for misaligned

**Severity:** S3 (a test that fails by the address of the stack; the allocators are right)

**Found:** 2026-12-31, `native.yml` on windows-11-arm, `std/heap/stack-fallback-raw.test.yo`:

```
  ✗ an alignment of 64 holds in the buffer over a misaligned buffer start
    the buffer does start misaligned (at std/heap/stack-fallback-raw.test.yo:152:3)
```

**Status:** fixed. The test needs a buffer that does not start at a multiple of 64, and took the field `data` of

```yo ignore
_Odd :: struct(pad : u8, data : Array(u8, 1024));
```

for one. The struct has the alignment 1, so it may start at an address that is 63 modulo 64, and then `data` starts at a
multiple of 64. `std/heap/fixed-buffer-raw.test.yo` had the same struct. Both now run over an array
and over its tail one byte later: one of two neighbouring addresses is no multiple of 64.
