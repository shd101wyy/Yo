# `FixedBufferAllocator` does not give back a block that became the most recent one

**Severity:** S3: after the block above it is released, the block below is the most recent one, and releasing it (or growing it) left its bytes in use until `reset`, so a scratch pattern of two live blocks released in reverse order reports an empty allocator as partly full.

Found 2026-12-06 while building `StackFallbackAllocator` (ZIG_STYLE_ALLOCATORS A1, `heap/a1-catalog`): its
first test released two buffer blocks in reverse order and the buffer did not come back.

## Reproducer

```yo
pragma(Pragma.AllowUnsafe);
{ FixedBufferAllocator } :: import("std/heap/fixed-buffer");
{ println } :: import("std/fmt");
main :: (fn() -> unit)({
  mut(buf) := Array(u8, 256).fill(u8(0));
  fba := FixedBufferAllocator.new(&mut buf.*);
  a := fba.allocator();
  p := a.alloc(usize(32), usize(16)).unwrap();
  q := a.alloc(usize(32), usize(16)).unwrap();
  Allocator.free(.Some(q), usize(32), usize(16));
  Allocator.free(.Some(p), usize(32), usize(16));
  println(`after releasing both: ${fba.used_bytes()} bytes in use, ${fba.live_blocks()} live`);
});
export(main);
```

Before the fix (the v0.2.84 seed, the tree's `std` at `integ/v0285-b1` `8341f8109`):

```text
after releasing both: 48 bytes in use, 0 live
```

After the fix:

```text
after releasing both: 0 bytes in use, 0 live
```

The block above was given back; the block below it, which then ended exactly where the next block would have
been carved, was not.

## Root cause

The module notes and `docs/en-US/EXPLICIT_ALLOCATORS.md` state Zig's rule: freeing the most recent block gives
its bytes back. Zig's `FixedBufferAllocator` decides "most recent" by address: `isLastAllocation(buf)` is
`buf.ptr + buf.len == buffer.ptr + end_index` (`lib/std/heap/FixedBufferAllocator.zig`), so a block that ends at
the bump offset is the most recent one whatever was carved and released above it.

`std/heap/fixed-buffer.yo` kept a second field for it, the record's `last`: the offset of the block carved last.
A reclaim rewound the bump offset and set `last` to its sentinel, so the block below, though it now ended at
the bump offset, no longer compared equal: `_release` gave nothing back and `_fba_realloc` moved it instead of
growing it in place. VERDICTS-79's data layout named that field; the row that would have caught it ("freeing
the most recent block reclaims its bytes") freed only the block carved last.

## Fix

The record is `{base, len, top}` and both decisions read the bump offset alone: a block that ends at `top` is
the most recent one. `std/heap/stack-fallback.yo`, built the same day on the same rule, has no `last` field.

## Verification

- `std/heap/fixed-buffer-raw.test.yo`, "a block that became the most recent one gives its bytes back": the
  first assertion fails without the fix (48 bytes in use) and passes with it (0), and the block grows in place.
- `std/heap/fixed-buffer.test.yo`, `fixed-buffer-raw.test.yo`, `stack-fallback.test.yo` and
  `stack-fallback-raw.test.yo` pass under the default allocator.
- On the stage 1 (the v0.2.84 seed compiling `src/` at `8341f8109` with this tree's `std`), AddressSanitizer
  and the leak verdict on: `fixed-buffer.test.yo` 6 passed and `fixed-buffer-raw.test.yo` 6 passed, each under
  the default allocator and under `--allocator system`; `fixed-buffer.test.yo` 6 passed under the thread
  sanitizer.
- The row "alignment padding in front of a released block stays taken …" states what the fix leaves as it
  was: the padding before a block is given back only by `reset`, as in Zig, so a block that ends below the
  bump offset is not the most recent one. Both module notes say so now.
- A `Box`-level reproducer was wrong: two 24-byte blocks of a `Box(i64)` have alignment padding between
  them, so the lower one does not end at the bump offset. The raw reproducer above is the one that shows
  the defect.
