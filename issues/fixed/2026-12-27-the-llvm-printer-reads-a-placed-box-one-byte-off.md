# The LLVM printer reads the payload of a placed `Box` one byte off

**Severity:** S3 — only behind `YO_BACKEND=auto`, which no release has: a read or a write through a `Box` made with `alloc : .Some(a)` touches the bytes one after the payload's address, so the program computes with garbage.

**Status:** FIXED 2026-12-28 (v0.2.96), in the change that adds `YO_BACKEND`; the reproducer prints `placed 7` under both backends.

**Found:** 2026-12-27, by comparing the two printers of lowered bodies. The C printer clears a bit there (`src/codegen/yir/places.yo`, `_box_payload`) and the LLVM printer did not.

```yo
{ println } :: import("std/fmt");
/// Reads the payload through the handle.
held :: (fn(b : &Box(i64)) -> i64)(b.*.* + i64(0));
main :: (fn() -> unit)({
  heap := Allocator.global();
  println(`global ${held(Box.new(i64(7)))}`);
  println(`placed ${held(Box.new(i64(7), alloc : .Some(heap)))}`);
});
export(main);
```

`YO_BACKEND=c` prints `placed 7`. `YO_BACKEND=auto`, with a compiler of 68ea1348ad, prints `placed 1513209474796486656`.

## Root cause

The word of a `Box` is its payload's address, and its lowest bit is set when an allocator of its own placed the payload ([`ALLOCATOR_PLACEMENT.md`](../../plans/reference/ALLOCATOR_PLACEMENT.md)). The step `deref-own` of a `Box` in `src/codegen/llvm/places.yo` used the word as the address.

`tests/explicit-allocators.test.yo` passes with that compiler: none of the functions it prints as IR reads a placed payload.

## Fix

`_untagged` clears the bit at that step. The case is in `tests/cli-cases/backend-auto-links-ir-with-the-c-chunks`.
