# `heap.Debug` reports a double free as a foreign pointer on macOS

**Severity:** S3 — the program still aborts at the second `free`, with the wrong one of the two messages.

Filed 2026-12-22, seen on macOS with two compilers (3 of 3 runs).

## Reproducer

`tests/cli-cases/heap-debug-double-free-aborts` on macOS, or its core:

```yo
pragma(Pragma.AllowUnsafe);
{ GlobalAllocator } :: import("std/allocator");
{ Debug } :: import("std/heap/debug");
{ System } :: import("std/heap/system");
global_allocator :: Debug(System, report_at_exit : true);
main :: (fn() -> unit)({
  p := unsafe(GlobalAllocator.malloc(usize(64)));
  unsafe(GlobalAllocator.free(p));
  unsafe(GlobalAllocator.free(p));
});
export(main);
```

Linux prints `heap.Debug: a block was freed twice`; macOS prints
`heap.Debug: free of a pointer it never handed out`.

## Root cause

`_checked` (`std/heap/debug.yo`) tells the two apart by the block's check word, which it reads from the header
of a block the backing heap has already freed. macOS clears freed blocks, so the word is neither `_ALIVE` nor
`_FREED`. The read is of freed memory on every platform: glibc leaves the word in place (its free-list links sit
at the start of the block), so the right answer on Linux depends on that too.

## Possible fixes

1. **A quarantine.** `Debug` keeps the last N freed blocks (N blocks, capped in bytes) under the counts lock and
   returns the oldest to the backing heap when a new one arrives. The check word of a recently freed block is then
   read from memory `Debug` still owns, on every backing heap. Costs: the held memory, delayed reuse, and a few
   lines of ring buffer. A double free older than the window still reads freed memory.
2. **One message for both.** `heap.Debug: a block was freed twice, or a pointer it never handed out was freed`.
   Small, and the message is never wrong, but it no longer tells the user which mistake to look for, and the read
   of freed memory stays.

## Recommendation

Fix 1, and give the fallback message the wording of fix 2: inside the window the answer is certain on every
platform, and outside it the message does not claim more than the header can show. A debug allocator is where
delaying reuse is wanted, since it also leaves the `0xDD` fill in place longer for a use after free.
