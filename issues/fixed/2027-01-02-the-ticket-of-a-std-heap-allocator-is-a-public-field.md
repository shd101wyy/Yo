# The `ticket` of a `std/heap` allocator is a public field

**Severity:** S1: a write to freed memory in a program without `unsafe`. In v0.2.99 as well.

**Status: FIXED** in v0.2.100 (2027-01-02). Found 2027-01-02 in the audit of std's safe functions over `unsafe` bodies.

```yo ignore
mut(outer) := FixedBufferAllocator.new(&mut long_lived.*);
{
  mut(inner) := FixedBufferAllocator.new(&mut short_lived.*);
  swap(&mut outer.ticket, &mut inner.ticket);
};
// `outer` now names the slot of the inner buffer, which is gone
```

```text
ERROR: AddressSanitizer: heap-use-after-free
WRITE of size 16
```

## Root cause

The handle borrows its buffer, and `ticket` says which slot of the registry serves it. The two belong together: the borrow checker keeps the buffer alive for as long as the handle that borrows it. With `ticket` public, two handles could swap theirs, and each then served blocks from the buffer of the other.

`FixedBufferAllocator` was run. `ArenaAllocator`, `StackFallbackAllocator`, `TlsfAllocator`, `FailingAllocator` and `LoggingAllocator` had the same public field, and were repaired by reading.

## Fix

`_ticket` and `_buf` are private to `std/heap` in all six. The program is E0406 (no field `ticket`).

Test: `tests/arena-origin.test.yo` (`_swap_the_tickets`).
