# A test of `FixedBufferAllocator` expects a stack buffer at a 16-byte address

**Severity:** S3 — the test fails where the compiler places an `Array(u8, 256)` at another address; the allocator is right.

- Filed: 2026-12-28, found by the gate G-T of `plans/backlog/BUNDLED_TOOLCHAIN.md` in a static musl program with no ASan. Status: fixed.

`std/heap/fixed-buffer-raw.test.yo`, "a block that became the most recent one gives its bytes back, and grows in place", frees two
blocks in reverse order and asserted `used_bytes() == 0`. The padding before the first block stays taken until the reset, as
the module says, and there is some when the buffer does not start at a multiple of 16:

```text
released in reverse order, the buffer is empty again (at std/heap/fixed-buffer-raw.test.yo:35:3)
```

ASan aligns stack arrays to 32 bytes, so the default test build never shows it. The test now asserts that the bytes of both
blocks are back and that the next block takes the first one's place.
