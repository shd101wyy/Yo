# An allocator written without `unsafe` can hand out any memory

**Severity:** S1: a program without `unsafe` writes to memory that is not its own. v0.2.99 was not run.

**Status: OPEN.** Found 2027-01-02 in the audit of std's safe functions over `unsafe` bodies. It needs a decision: see "What could change".

```yo ignore
K :: struct();
impl(K, AllocOps(
  alloc : (fn(state : *Self, size : usize, align : usize) -> ?*void)(.Some((*void)((*u8)("0123456789012345678901234567890123456789")))),
  realloc : (fn(state : *Self, ptr : ?*void, old_size : usize, new_size : usize, align : usize) -> ?*void)(ptr),
  free : (fn(state : *Self, ptr : ?*void, size : usize, align : usize) -> unit)(())
));
_S :: K();
main :: (fn() -> unit)({
  mut(x) := ArrayList(i32).new(alloc : .Some(Allocator.from(&_S)));
  x.push(i32(1)); // writes into the text of the string literal
});
```

```text
AddressSanitizer: SEGV
```

## Root cause

`ArrayList` and every other container trust what an allocator returns: the block is `size` bytes long, aligned, writable, and nobody else's. `AllocOps` is a trait that any program may implement, and an implementation that breaks this promise needs no `unsafe(...)`: a pointer may be made from a string literal and returned. `Allocator.from` takes the implementor by `&(T, static)`, so its call is safe as well (`plans/reference/ALLOCATOR_PLACEMENT.md` §11.1: the implementor writes `unsafe(...)` because its receiver is raw; this one never reads its receiver).

`GlobalAlloc` (`std/heap`) has the same shape and the same promise. It was not run.

## What could change

1. `impl(T, AllocOps(...))` and `impl(T, GlobalAlloc(...))` are written inside `unsafe(...)`, as `unsafe(impl(T, Send()))` is. The writer of the allocator says so once, and its users write nothing. Rust's `unsafe trait GlobalAlloc` is this.
2. `Allocator.from` needs `unsafe(...)`, as `Allocator.from_raw` does. It puts the word at the user's place, where the promise is not known.

The first is the better one: the word stands where the promise is made.
