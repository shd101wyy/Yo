# A TLSF double free of a block merged into its lower neighbour is not detected

**Severity:** S2. Heap corruption with no diagnostic. On a `Tlsf` root (or a `TlsfAllocator`), freeing a block whose
lower physical neighbour is already free, and then freeing the same pointer again, passes `TlsfHeap`'s double-free
check: the second free grows the free neighbour over the live blocks after it and decrements `live_blocks` a second
time. The manual promised that a double free aborts with its message.

Found 2026-12-14 by the second reader of `v0289/c0end` at `d6b3cedbd` (`std/heap/tlsf.yo:445`, `:458–462`).

## Reproducer

`tests/cli-cases/heap-tlsf-double-free-after-a-merge-aborts/fixture/main.yo`:

```yo
pragma(Pragma.AllowUnsafe);
{ println } :: import("std/fmt");
{ GlobalAllocator } :: import("std/allocator");
{ Tlsf } :: import("std/heap/tlsf");
registry :: import("std/heap/registry");
_HEAP :: Array(u8, usize(65536)).comptime_fill(u8(0));
global_allocator :: Tlsf(addr_of(_HEAP), report_at_exit : false);
main :: (fn() -> unit)({
  a := unsafe(GlobalAllocator.malloc(usize(64)));
  b := unsafe(GlobalAllocator.malloc(usize(64)));
  c := unsafe(GlobalAllocator.malloc(usize(64)));
  at_a := registry.address_of(a.unwrap());
  at_b := registry.address_of(b.unwrap());
  at_c := registry.address_of(c.unwrap());
  println(`a, b, c side by side: ${(at_a < at_b) && ((at_b - at_a) == (at_c - at_b))}`);
  unsafe(GlobalAllocator.free(a));
  unsafe(GlobalAllocator.free(b));
  unsafe(GlobalAllocator.free(b));
  println("freed b twice");
});
export(main);
```

With the stage-1 binary of `d6b3cedbd` (sha256 `a0a33dd2…`) and that commit's std, inside `nix develop`
(`~/Workspace/Yo-wt/v89-c0end-logs/f1-probe/probe.txt`):

```text
$ yo compile main.yo --std-path <d6b3cedbd>/std --cc clang -o app-old && ./app-old; echo rc=$?
Using the root module's global_allocator
a, b, c side by side: true
freed b twice
rc=0
```

## Root cause

`_free_block` (`std/heap/tlsf.yo`) checks the freed block's own header for the free bit. When the block's lower
physical neighbour is free, the block merges into it: only the neighbour's header gets `_FREE`, and the absorbed
block's header keeps `_FREE` clear (with `_PREV_FREE` set and `prev_phys` naming the neighbour). A second free of the
same pointer passes the check, takes the `_PREV_FREE` branch with the stale `prev_phys`, adds the block's size to the
already-merged neighbour a second time (so the free block now covers the live `c`), and decrements `live_blocks` again.

The upper-neighbour merge has no such gap: the absorbed upper block was free, and its header keeps its free bit.

## Fix

`_free_block` sets `_FREE` on the absorbed block's own header before it moves to the neighbour. The header lies inside
the neighbour's free block, past the neighbour's free-list links (the neighbour holds at least `_MIN_BLOCK` bytes and
its links are the two words after its header), so nothing the heap keeps there overwrites it while the merged block
stays free. The second free then aborts with `TlsfHeap.free: the block was freed twice`.

What stays unchecked, and the manual now says so: once a later allocation reuses the memory of the freed block's header
(the merged block is handed out again, or split so that a new header or free-list link lands there), a second free of
the old pointer reads whatever is there and cannot be told from a live block.

## Test

`tests/cli-cases/heap-tlsf-double-free-after-a-merge-aborts`: the program above prints `a, b, c side by side: true`,
then the second free aborts with the message (exit status not 0). On the tree before the fix it prints
`freed b twice` and exits 0, so the case fails there.

## Fixed

Fixed on branch `v0289/c0end` (2026-12-14), in the same PR that introduced `heap.Tlsf`.
