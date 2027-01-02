# Explicit Allocators

Every value in Yo has one owner and is dropped when its owner goes away; a
shared `Rc` or `Arc` cell is freed with its last handle. An **explicit
allocator** adds a second, independent choice: **where** the object's bytes live. You can put a whole computation's
objects in one allocator, count every allocation a library makes, or give a
subsystem its own memory budget, without changing how the objects are used or
when they are freed.

The page has two halves. The first is for using allocators: placing a value,
placing a container, choosing the process heap. The second, from
[Writing your own allocator](#writing-your-own-allocator) on, is for writing them.

- [The model](#the-model)
- [Quick start](#quick-start)
- [Placement: the `alloc` argument](#placement-the-alloc-argument)
- [Containers](#containers)
- [When to use an explicit allocator](#when-to-use-an-explicit-allocator)
- [The std allocators: `std/heap`](#the-std-allocators-stdheap)
- [The process heap: `global_allocator`](#the-process-heap-global_allocator)
- [Threads and async tasks](#threads-and-async-tasks)
- [Writing your own allocator](#writing-your-own-allocator)
- [The low-level `Allocator` API](#the-low-level-allocator-api)
- [A pool for one type: `MemoryPool`](#a-pool-for-one-type-memorypool)
- [The origin arena: `Arena`](#the-origin-arena-arena)
- [Debugging: the leak report](#debugging-the-leak-report)
- [Cost](#cost)
- [Limits](#limits)

## The model

**The allocator decides placement, and ownership decides lifetime.**
These are two separate concerns:

- An object placed by an explicit allocator is still released the moment its
  owner drops it, exactly like any other object. Nothing is freed "when
  the allocator goes away" behind your back.
- The release always returns the block to the allocator that made it. Every
  block carries its owner in a prefix in front of the returned pointer (16
  bytes, or the block's alignment when that is larger), so a block freed on another thread, or long after the code that
  created it returned, still goes back to the right place. There is no way to
  free a block into the wrong allocator.

What Yo does not check is the allocator's own lifetime against its blocks:
its context and vtable must outlive every block it handed out. A state that
`ctx` points at must also outlive every `Allocator` value built from it.
`Allocator.from(&STATE)` takes only a state that lives for the whole program, so
nothing is left to promise; `Allocator.from_raw(p)` takes a raw pointer, and the
`unsafe(...)` around the call is where the promise is made (see
[Writing your own allocator](#writing-your-own-allocator) and
[MEMORY_SAFETY.md](./MEMORY_SAFETY.md#explicit-allocators)).

**Global by default, placement by argument.** A creation with no allocator
argument always goes to the global allocator. No caller can set an allocation scope:
what a call such as `ArrayList(i32).new()` or `Rc.new(v)` does never depends on
its caller. Every placement in another allocator is visible at the creation
site, as one argument.

## Quick start

An `Allocator` is a value. `Allocator.global()` is the global allocator as
such a value, and [Writing your own allocator](#writing-your-own-allocator)
shows a counting one; the code below places the same way with either. The methods
of `Allocator` are in `std/allocator`: a program that imports no other std module
writes `import("std/allocator")` to use `Allocator.global()`.

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");

Point :: struct(x : i32, y : i32);

main :: (fn() -> unit)({
  a := Allocator.global();
  {
    // One cell, placed in `a` by its `alloc` argument.
    p := Rc.new(Point(x : i32(3), y : i32(4)), alloc : .Some(a));
    // A list whose buffer, and every growth of it, lives in `a`.
    mut(xs) := ArrayList(i32).new(alloc : .Some(a));
    xs.push(p.*.x);
    // No argument: the global allocator.
    mut(ys) := ArrayList(i32).new();
    ys.push(p.*.y);
    println(`${xs.len() + ys.len()}`); // 2
  };
  // `p` and `xs` are gone, so their blocks went back to `a`.
});
export(main);
```

## Placement: the `alloc` argument

The handle constructors `Box.new`, `Rc.new` and `Arc.new` (`Box(T).new`,
`Rc(T).new`, `Arc(T).new` with the type written) take an optional `alloc : Option(Allocator)`. `.Some(a)`
places the cell in `a`; the default, `.None`, places it on the global
allocator. The cell is freed through the allocator that placed it, on
whichever thread drops the last handle. Yo does not wrap a value into an
`Option`, so the caller writes `.Some(...)`:

```yo
// `a` is any `Allocator` value.
b := Box.new(i32(1), alloc : .Some(a));
r := Rc.new(i32(2), alloc : .Some(a));
c := Arc.new(i32(3), alloc : .Some(a));
```

A function that lets its caller place what it creates declares the same
defaulted parameter and passes it on. `Allocator`, `Option(Allocator)` and a
struct holding one are opaque handles, and a call that passes
one needs no `unsafe(...)`:

```yo
{ ArrayList } :: import("std/collections/array-list");

Node :: struct(name : i32, kids : ArrayList(i32));
make_node :: (fn(name : i32, (alloc : Option(Allocator)) ?= .None) -> Rc(Node))(
  Rc.new(Node(name : name, kids : ArrayList(i32).new(alloc : alloc)), alloc : alloc)
);
```

Everything a program creates without such an argument is global:

- the box of a trait object (`dyn(Box.new(v, alloc : .Some(a)))` places an owned
  `Box(Dyn(...))`, `dyn(Rc.new(v, alloc : .Some(a)))` a shared `Rc(Dyn(...))`),
- interpolated strings (build a placed one with
  `StringBuilder.new(alloc : .Some(a))`),
- closure environments,
- the state machines of `io.async` tasks (`io.spawn(f, alloc : .Some(a))`
  places a spawned task's block, `BoxFuture.new(f, alloc : .Some(a))` a boxed
  future),
- the runtime's own bookkeeping (event-loop structures, thread pools).

`Box.new`, `Rc.new` and `Arc.new` call `a`'s `alloc` directly. The cell
remembers `a`: `Box.allocator(&b)`, `Rc.allocator(&h)` and `Arc.allocator(&h)`
return it, or `.None` for a cell on the global allocator. `Rc.make_mut` and
`Arc.make_mut` keep it: when they move the handle to a fresh cell, that cell is
placed in the allocator of the old one.

## Containers

The mutable containers' constructors take the same defaulted
`alloc : Option(Allocator)` as `Box.new`, `Rc.new` and `Arc.new`. Without it a container is
global, and so are the types built on them (`String`, an interpolation):

| Container       | Constructors taking `alloc`              | Placed copy    |
| --------------- | ---------------------------------------- | -------------- |
| `ArrayList(T)`  | `new(alloc : …)`, `with_capacity(n, alloc : …)` | `clone_in(a)` |
| `HashMap(K, V)` | `new(alloc : …)`, `with_capacity(n, alloc : …)` | `clone_in(a)` |
| `HashSet(T)`    | `new(alloc : …)`, `with_capacity(n, alloc : …)` |               |
| `Deque(T)`      | `new(alloc : …)`, `with_capacity(n, alloc : …)` |                |
| `StringBuilder` | `new(alloc : …)`, `with_capacity(n, alloc : …)` | `clone_in(a)` |
| `String`        |                                          | `clone_in(a)`  |

```yo
{ ArrayList } :: import("std/collections/array-list");

main :: (fn() -> unit)({
  a := Allocator.global(); // any `Allocator` value
  mut(xs) := ArrayList(i32).with_capacity(usize(8), alloc : .Some(a));
  xs.push(i32(1));
  mut(ys) := xs.clone_in(Allocator.global()); // a copy placed explicitly
  ys.push(i32(2));
});
export(main);
```

A container remembers its allocator. Every growth, shrink and final release of
its buffer goes back to the allocator it was created with. `xs.allocator()`
returns that allocator, or `.None` for a container on the global allocator. A
`clone()` lands where its source lives: the clone of a list, map or `String` in
an explicit allocator is in the same allocator, and the clone of a global
container is global. `clone_in(a)` puts the copy's buffer in `a` instead,
wherever the source lives; the copied elements go wherever their own `clone`
puts them.

A placed container allocates once at construction (an `ArrayList`, `Deque` or
`StringBuilder` takes a block holding only the owner prefix, a `HashMap` its
16 buckets), because its buffer is how it remembers the allocator. A global
`new()` allocates nothing until the first insertion.

The container's own size does not change: the allocator is recorded in the
owner prefix of its buffer, with one bit of an existing word marking it.

## When to use an explicit allocator

An allocator changes **where** bytes come from, not how much
memory-management work runs: every drop and every release still happens. What it does buy:

- **Accounting.** A counting allocator shows what a library, a subsystem or a
  test allocates and whether all of it came back.
- **Budgets.** An allocator may refuse a request by returning `.None`; the
  `try_` container operations report that as `AllocError.OutOfMemory`.
- **Locality.** An allocator that hands out blocks from one region keeps a
  piece of work's objects next to each other.

It is not a general speedup: a general-purpose heap is already fast on its
fast path, so measure before expecting a win.

| You want | Use |
| --- | --- |
| another heap for the whole program | `global_allocator :: …` ([The process heap](#the-process-heap-global_allocator)) |
| a round of work whose memory is reused by the next | `ArenaAllocator`; for plain values, `Arena`, which the borrow checker checks |
| no heap at all for a piece of work | `FixedBufferAllocator` over an array |
| a small buffer first, the heap for the rest | `StackFallbackAllocator` |
| a long-running workload in a fixed region | `TlsfAllocator`, or `Tlsf` for the whole program |
| to test what happens when memory runs out | `FailingAllocator` |
| to see each allocation | `LoggingAllocator` |
| blocks of libc's heap, or whole pages | `CAllocator`, `PageAllocator` |
| many items of one type, behind raw pointers | `MemoryPool(T)` |
| anything else | [your own](#writing-your-own-allocator) |

## The std allocators: `std/heap`

`std/heap` holds allocators built on the `Allocator` interface, one module per
allocator.

### `FixedBufferAllocator` (`std/heap/fixed-buffer`)

A bump allocator over a buffer that you lend to it for its whole life:

```yo
{ FixedBufferAllocator } :: import("std/heap/fixed-buffer");
{ ArrayList } :: import("std/collections/array-list");
{ println } :: import("std/fmt");

main :: (fn() -> unit)({
  mut(buf) := Array(u8, 4096).fill(u8(0));
  fba := FixedBufferAllocator.new(&mut buf.*); // `buf` is lent until `fba` is dropped
  {
    mut(xs) := ArrayList(i32).new(alloc : .Some(fba.allocator()));
    xs.push(i32(1));
    b := Box.new(i32(2), alloc : .Some(fba.allocator()));
    println(`${fba.live_blocks()} blocks, ${fba.used_bytes()} of ${fba.capacity()} bytes, ${xs.len() + usize(b.*)}`);
  };
  println(`${fba.live_blocks()} blocks after the scope`); // 0
});
export(main);
```

| Member | What it does |
| --- | --- |
| `FixedBufferAllocator.new(buf : &mut [u8]) -> Self` | An allocator over `buf`. `&mut buf.*` lends an `Array(u8, N)`. |
| `allocator(self : &Self) -> Allocator` | The value to pass as `alloc : .Some(a)`. Copies may go anywhere, other threads included. |
| `capacity`, `used_bytes`, `live_blocks` (`self : &Self`) | The buffer's length; the bytes in use (owner prefixes and alignment padding included); the blocks placed and not yet released. |
| `reset(self : &mut Self)` | Rewinds to an empty buffer. `Allocator` values made before it stay valid. |

- **The buffer is lent for the allocator's whole life.** Until the handle is
  dropped, the buffer cannot be read, written or moved (E0911), and the handle
  cannot outlive the buffer: returning it (E0912), storing it in an outer
  binding (E0911), in an `Rc`, in a module-level binding or in a thread's
  captures (E0909) are compile errors. The handle itself may be moved.
- **Blocks are released before the allocator.** The allocator counts its
  blocks. Dropping it while one is live panics, as does `reset`:

  ```text
  FixedBufferAllocator dropped while blocks placed in it are live (live blocks: 1, bytes: 32). Release every block before the allocator is dropped.
  ```

  A container returned out of the function that owns the allocator ends
  this way.
- **An `Allocator` value that outlives its allocator panics.** The value names
  the allocator by a ticket, not by its address. After the drop, an
  allocation through it panics (`allocation through a FixedBufferAllocator
  that was dropped: this Allocator value outlived the allocator it came
  from`), even when a later allocator reuses the same slot; a `realloc` or a
  `free` routed to it panics the same way.
- **Bump allocation.** Each block takes the next suitably aligned bytes.
  Releasing the most recent block gives its bytes back; releasing any other
  gives nothing back until `reset`. The alignment padding in front of a block
  stays taken until the reset, so a block is the most recent one exactly when
  it ends at `used_bytes()`. Growing the most recent block happens in place;
  another block that grows moves. When the buffer is full, the
  allocator returns `.None`: a placed `Box.new` then panics with out of
  memory, and a container's `try_` operation reports
  `AllocError.OutOfMemory`.
- **Thread-safe.** Every operation takes the allocator's lock, so a block may
  be released on another thread, and several threads may allocate through
  copies of one `Allocator`.

### `StackFallbackAllocator` (`std/heap/stack-fallback`)

A bump allocator over a buffer that you lend to it, with a fallback allocator
for what the buffer cannot serve: the small allocations of a scope come from
the buffer, the rest from the fallback allocator.

```yo
{ StackFallbackAllocator } :: import("std/heap/stack-fallback");
{ ArrayList } :: import("std/collections/array-list");
{ println } :: import("std/fmt");

main :: (fn() -> unit)({
  mut(buf) := Array(u8, 1024).fill(u8(0)); // `buf` is lent until `sfa` is dropped
  sfa := StackFallbackAllocator.new(&mut buf.*, Allocator.global());
  {
    mut(xs) := ArrayList(i32).new(alloc : .Some(sfa.allocator()));
    xs.push(i32(1));
    big := Box.new(Array(u8, 4096).fill(u8(0)), alloc : .Some(sfa.allocator())); // larger than the buffer
    println(`${sfa.live_blocks()} blocks, ${sfa.used_bytes()} bytes of the buffer`); // 2 blocks, 32 bytes of the buffer
  };
  println(`${sfa.live_blocks()} blocks after the scope`); // 0
});
export(main);
```

| Member | What it does |
| --- | --- |
| `StackFallbackAllocator.new(buf : &mut [u8], fallback : Allocator) -> Self` | An allocator over `buf`, taking from `fallback` what `buf` cannot serve. |
| `allocator(self : &Self) -> Allocator` | The value to pass as `alloc : .Some(a)`. |
| `capacity`, `used_bytes`, `live_blocks` (`self : &Self`) | The buffer's length; the bytes of the buffer in use; the blocks placed and not yet released, from the buffer and from the fallback allocator alike. |
| `reset(self : &mut Self)` | Rewinds to an empty buffer. `Allocator` values made before it stay valid. |

- **The buffer is lent for the allocator's whole life**, under the same rules
  as `FixedBufferAllocator`'s (E0911, E0912, E0909).
- **Every block belongs to this allocator**, whichever of the two served it:
  it is released here and it counts as live here. A container returned out of
  the function that owns the allocator ends as for `FixedBufferAllocator`, even
  when its blocks came from the fallback allocator:

  ```text
  StackFallbackAllocator dropped while blocks placed in it are live (live blocks: 1, bytes: 32). Release every block before the allocator is dropped.
  ```

- **In the buffer, bump allocation** as for `FixedBufferAllocator`: the most
  recent buffer block gives its bytes back and grows or shrinks in place; any
  other buffer block that grows moves, to the buffer or to the fallback
  allocator. A block the fallback allocator served is resized by the fallback
  allocator.
- **A stale `Allocator` value panics**, as for `FixedBufferAllocator`
  (`allocation through a StackFallbackAllocator that was dropped: ...`).
- **Thread-safe.** The fallback allocator is called under the allocator's lock.

### `ArenaAllocator` (`std/heap/arena`)

A bump allocator over chunks it takes from a backing allocator: it asks for a
chunk, carves blocks from it, and asks for a larger one, half as large again,
when a block does not fit. `reset` makes the next round of work allocate from
the chunks the last round left.

```yo
{ ArenaAllocator, ResetMode } :: import("std/heap/arena");
{ ArrayList } :: import("std/collections/array-list");
{ println } :: import("std/fmt");

main :: (fn() -> unit)({
  mut(arena) := ArenaAllocator.new(Allocator.global()); // chunks come from the global allocator
  mut(round) := i32(0);
  while(round < i32(3), {
    {
      mut(xs) := ArrayList(i64).new(alloc : .Some(arena.allocator()));
      mut(i) := i64(0);
      while(i < i64(1000), {
        xs.push(i);
        i = (i + i64(1));
      });
      println(`round ${round}: ${xs.len()} items, ${arena.capacity()} bytes of chunks`); // 19456 bytes in every round
    };
    _ := arena.reset(ResetMode.RetainCapacity); // keep one chunk as large as all of them
    round = (round + i32(1));
  });
});
export(main);
```

| Member | What it does |
| --- | --- |
| `ArenaAllocator.new(backing : Allocator) -> Self` | An empty arena that takes its chunks from `backing`. It asks for no chunk before the first block. |
| `allocator(self : &Self) -> Allocator` | The value to pass as `alloc : .Some(a)`. |
| `capacity`, `live_blocks` (`self : &Self`) | The bytes of every chunk, headers included; the blocks placed and not yet released. |
| `reset(self : &mut Self, mode : ResetMode) -> bool` | Rewinds to an empty arena. `ResetMode.FreeAll` returns every chunk; `RetainCapacity` keeps one chunk as large as all of them together; `RetainWithLimit(limit : n)` keeps at most `n` bytes. `false` when the backing allocator could not make the retained chunk, in which case the newest chunk is kept as it is. `Allocator` values made before it stay valid. |

- **Blocks die before the arena.** A block placed here may belong to an owner
  anywhere in the program, so dropping the arena, or calling `reset`, while one
  is live panics instead of returning the chunk under it:

  ```text
  ArenaAllocator dropped while blocks placed in it are live (live blocks: 1, bytes: 32). Release every block before the allocator is dropped.
  ```

- **Bump allocation.** The most recent block gives its bytes back and grows or
  shrinks in place while its chunk has room; any other block that grows moves.
  The drop returns every chunk to the backing allocator.
- **A stale `Allocator` value panics**, as for `FixedBufferAllocator`
  (`allocation through an ArenaAllocator that was dropped: ...`).
- **The arena owns no buffer**, so unlike `FixedBufferAllocator` the handle may
  be returned, stored or sent to a thread.
- **Thread-safe.** The backing allocator is called under the arena's lock.
- **For values whose lifetime the compiler should check**, use the origin
  arena instead ([The origin arena: `Arena`](#the-origin-arena-arena)).

### `TlsfAllocator` (`std/heap/tlsf`)

A general-purpose allocator over a buffer that you lend to it: blocks are
freed in any order, each freed block merges with the free blocks beside it, and
`alloc`, `free` and an in-place `realloc` take constant time (the two-level
segregated fit algorithm). Use it where a long-running workload must live in a
fixed region.

```yo
{ TlsfAllocator } :: import("std/heap/tlsf");
{ ArrayList } :: import("std/collections/array-list");
{ println } :: import("std/fmt");

main :: (fn() -> unit)({
  mut(buf) := Array(u8, 65536).fill(u8(0)); // `buf` is lent until `tlsf` is dropped
  tlsf := TlsfAllocator.new(&mut buf.*);
  mut(round) := i32(0);
  while(round < i32(100), {
    mut(xs) := ArrayList(i64).new(alloc : .Some(tlsf.allocator()));
    mut(i) := i64(0);
    while(i < i64(500), {
      xs.push(i);
      i = (i + i64(1));
    });
    round = (round + i32(1));
  });
  println(`${tlsf.live_blocks()} blocks live, peak ${tlsf.peak_bytes()} bytes of ${tlsf.capacity()}`); // 0 blocks live, peak 4128 bytes of 65520
});
export(main);
```

| Member | What it does |
| --- | --- |
| `TlsfAllocator.new(buf : &mut [u8]) -> Self` | An allocator over `buf`. About 8.5 KiB of it holds the control block; a smaller buffer serves nothing. |
| `allocator(self : &Self) -> Allocator` | The value to pass as `alloc : .Some(a)`. |
| `capacity`, `used_bytes`, `peak_bytes`, `live_blocks` (`self : &Self`) | The bytes of the buffer the heap uses; the bytes in live blocks, headers included; the most that has been; the blocks placed and not yet released. |

- **The buffer is lent for the allocator's whole life**, under the same rules
  as `FixedBufferAllocator`'s (E0911, E0912, E0909), and dropping the
  allocator while a block is live panics as it does.
- **Exhaustion is `.None`** from the allocator; a placed `Box.new` then panics
  with out of memory. The classes reach 4 GiB less 17 bytes, so a larger
  buffer is used up to that.
- **A stale `Allocator` value panics**, as for `FixedBufferAllocator`.
- **Thread-safe.** Every operation takes the allocator's lock.

### `FailingAllocator` (`std/heap/failing`)

A wrapper over another allocator that refuses its calls from a chosen one on,
for testing out-of-memory paths:

```yo
{ FailingAllocator } :: import("std/heap/failing");
{ ArrayList } :: import("std/collections/array-list");
{ println } :: import("std/fmt");

main :: (fn() -> unit)({
  failing := FailingAllocator.new(Allocator.global(), usize(1)); // call 1 of each kind fails
  mut(xs) := ArrayList(i32).new(alloc : .Some(failing.allocator()));
  mut(i) := i32(0);
  while(i < i32(5), {
    match(
      xs.try_push(i),
      .Ok(_) => println("pushed"),
      .Err(_) => println("out of memory")
    );
    i = (i + i32(1));
  }); // pushed, four times; the fifth needs the second buffer, reallocation 1
});
export(main);
```

| Member | What it does |
| --- | --- |
| `FailingAllocator.new(child : Allocator, fail_index : usize) -> Self` | An allocator over `child` whose call number `fail_index` is refused. |
| `allocator(self : &Self) -> Allocator` | The value to pass as `alloc : .Some(a)`. |
| `has_induced_failure(self : &Self) -> bool` | Whether a call was refused yet. |
| `live_blocks(self : &Self) -> usize` | The blocks placed through this allocator and not yet released. |

- **One failure index, two counters.** `alloc` and `realloc` are counted
  separately, each from 0. The call whose number is `fail_index` is refused,
  and so is every later call of that kind: the allocator returns `.None`, which
  a container's `try_` operation reports as `AllocError.OutOfMemory` and a
  placed `Box.new` as a panic. `free` is never refused.
- **Blocks die before the allocator**, and **a stale `Allocator` value panics**,
  as for `FixedBufferAllocator`.
- **Thread-safe.**

### `LoggingAllocator` (`std/heap/logging`)

A wrapper over another allocator that writes one line per call to the log:

```yo
{ LoggingAllocator } :: import("std/heap/logging");
log :: import("std/log");

main :: (fn() -> unit)({
  log.set_level(log.Level.Debug); // the default filter, Info, drops a Debug line
  logging := LoggingAllocator.new(Allocator.global(), log.Level.Debug);
  {
    b := Box.new(i32(7), alloc : .Some(logging.allocator()));
    drop(b);
  };
});
export(main);
// To stderr:
// [DEBUG] [heap] alloc 20 bytes, alignment 16
// [DEBUG] [heap] free 20 bytes, alignment 16
```

| Member | What it does |
| --- | --- |
| `LoggingAllocator.new(child : Allocator, level : log.Level) -> Self` | An allocator over `child` whose calls are logged at `level`. |
| `allocator(self : &Self) -> Allocator` | The value to pass as `alloc : .Some(a)`. |

- **The lines go through `std/log`**, with the target `heap`: the log's level
  filter, its output and its sinks apply. `new` takes the level every line of
  this allocator is written at.
- **A line names the call and the raw block**: `alloc`, `realloc` or `free`,
  the sizes and the alignment the child allocator is asked for, owner prefix
  included. A refused call's line ends in `: refused`.
- **Blocks die before the allocator**, and **a stale `Allocator` value panics**,
  as for `FixedBufferAllocator`.
- **Thread-safe.** The line is written after the allocator's lock is released.
  A log sink may free a block placed in this allocator, but must not free one
  placed in a `LoggingAllocator` that has another `LoggingAllocator` below it:
  the lower one writes its line while the upper one holds its lock, and waits
  for the sink.

### `CAllocator` (`std/heap/system`)

The C library's own heap (`malloc`, `realloc`, `free`) as an `Allocator` value:

```yo
{ CAllocator } :: import("std/heap/system");

main :: (fn() -> unit)({
  a := CAllocator.allocator();
  b := Box.new(i32(7), alloc : .Some(a)); // a cell on the C library's heap
  drop(b); // b ends here, and its block goes back to `a`
});
export(main);
```

- **libc, whatever the global allocator is.** On a root that declares `Tlsf`
  the global allocator is one region with a size fixed at build time, and
  `CAllocator` places a block outside it. On `Mimalloc` it places a block in
  libc's heap rather than mimalloc's.
- **A block carries the owner prefix**, as every `Allocator` block does: the
  pointer handed out is not the one libc allocated. A buffer that a C library
  will `free` itself, or one it `malloc`ed, is exchanged with `std/libc`'s
  `malloc` and `free` directly.
- **No state.** Nothing can outlive it, and no block is counted.
- **Thread-safe.**

### `PageAllocator` (`std/heap/page`)

Whole pages of virtual memory from the operating system, one system call per
allocation and release:

```yo
{ PageAllocator } :: import("std/heap/page");

main :: (fn() -> unit)({
  a := PageAllocator.allocator();
  b := Box.new(i32(7), alloc : .Some(a)); // a page of its own
  drop(b); // b ends here, and its block goes back to `a`
});
export(main);
```

- **A block is whole pages.** An allocation maps the owner prefix and the size,
  rounded up to the page size (`std/sys/pages`'s `page_size()`); a release
  unmaps them. Nothing is reused in between, so this is the slowest allocator
  in `std/heap` and the one that returns memory to the system at once. A
  placed `Box.new` costs one page.
- **Page-aligned on request.** A block is page-aligned when it asks for
  `align = page_size()`; an alignment above the page size is served with more
  pages still.
- **Resizing** that stays within the block's pages is in place; a grow moves by
  `mremap` on Linux and by copying elsewhere; a shrink releases the pages above.
- **No state**, and **thread-safe**: no two blocks share a page.
- **Not on wasm.** Importing the module there is a compile error: both wasm
  targets have a C library heap, and a second one beside it would be unsound.

## The process heap: `global_allocator`

Every block created without an `alloc` argument comes from the **global
allocator**, the process heap. The root module, the file you give to
`yo compile` or name as `root` in `build.yo`, chooses it by binding
`global_allocator` to a value whose type implements `GlobalAlloc`
(`std/heap`):

```yo
{ println } :: import("std/fmt");
{ System } :: import("std/heap/system");

global_allocator :: System; // the C library's heap

main :: (fn() -> unit)({
  s := `${i32(6) * i32(7)}`;
  println(&s);
});
export(main);
```

Without a declaration the heap is the C library's, the one `System` names. Write
`::`: `global_allocator := v` is an ordinary module-level binding and chooses no
heap.

- **The value is the allocator's state.** The compiler emits it once, as the
  static `__yo_global_allocator`, before anything runs: the runtime and the
  module-level initializers allocate through it. So it must be known at compile
  time and hold no heap value, and a pointer in it must be null, a function or
  `addr_of` of a `::` constant (E0961). State that needs setting up at run
  time (a region's headers, a mapping) is stored in its "not yet" form and set
  up by the first call, under a once-protocol the allocator owns. Give a field
  that holds a pointer a name that starts with `_`, or the `unsafe(...)` in the
  impl is E1003.
- **`addr_of(global_allocator)` is the running static.** Reading
  `global_allocator` by value is E0963: it would copy the state it was
  declared with.
- **Only the root declares it** (E0960 in an imported module or a library
  build: a library's blocks always come from the C library's heap), and only a
  `GlobalAlloc` type can be bound (E0962). A test file is the root of its test
  binary, so it may declare one too; `yo test --allocator debug` wraps the
  declared heap with the leak and use-after-free checks.
- **A program that links a Yo library is on `System`.** A block the library
  returns comes from the C library's heap, so a root that declares any other
  heap and links a Yo library (`exe.link(lib)` in `build.yo`) fails the build,
  naming the library (E0966). Code imported as source allocates on the
  program's own heap and has no such limit.
- **The calls are direct.** The six C entry points the generated code uses call
  the type's three methods on the static, with no table in between.

`GlobalAlloc` is the C library's allocation family, with an alignment and an
unsized `free`:

```yo ignore
GlobalAlloc :: trait(
  alloc : (fn(state : *Self, size : usize, align : usize) -> ?*void),
  realloc : (fn(state : *Self, ptr : ?*void, new_size : usize, align : usize) -> ?*void),
  free : (fn(state : *Self, ptr : ?*void, align : usize) -> unit)
);
```

- **`state : *Self` is the static itself.** Every thread calls through it at
  once, so its state is changed atomically (`std/libc/stdatomic`'s inline
  atomics, such as `atomic_size_t`) or under the allocator's own lock.
- **`alloc` and `realloc` return `.None` on failure** and never panic; the
  caller reports the failure and aborts. A result is aligned to
  `max(align, 16)`; `realloc` keeps the smaller of the two sizes and leaves the
  block untouched when it fails; `free(.None)` does nothing.
- **A method never allocates through the global allocator**: no container, no
  `String`, no interpolation, no `Rc`. Under `Debug` ([below](#debug-stdheapdebug))
  and `yo test --allocator debug` such a call aborts with "the global allocator
  allocated through itself"; without them it recurses without end.

A heap that counts its live blocks over the C library's:

```yo
{ println } :: import("std/fmt");
{ GlobalAlloc } :: import("std/heap");
{ System, SystemAlloc } :: import("std/heap/system");
{
  atomic_size_t,
  memory_order_relaxed,
  atomic_load_size_t,
  atomic_fetch_add_size_t,
  atomic_fetch_sub_size_t
} :: import("std/libc/stdatomic");

LiveCount :: struct(blocks : atomic_size_t);
impl(
  LiveCount,
  GlobalAlloc(
    alloc : (fn(state : *Self, size : usize, align : usize) -> ?*void)({
      block := SystemAlloc.alloc(unsafe(addr_of(System)), size, align);
      if(block.is_some(), {
        _old := unsafe(atomic_fetch_add_size_t(addr_of(state.*.blocks), usize(1), memory_order_relaxed));
      });
      block
    }),
    realloc : (fn(state : *Self, ptr : ?*void, new_size : usize, align : usize) -> ?*void)({
      grown := SystemAlloc.realloc(unsafe(addr_of(System)), ptr, new_size, align);
      // A `realloc` of `.None` is an `alloc`.
      if(ptr.is_none() && grown.is_some(), {
        _old := unsafe(atomic_fetch_add_size_t(addr_of(state.*.blocks), usize(1), memory_order_relaxed));
      });
      grown
    }),
    free : (fn(state : *Self, ptr : ?*void, align : usize) -> unit)({
      if(ptr.is_some(), {
        _old := unsafe(atomic_fetch_sub_size_t(addr_of(state.*.blocks), usize(1), memory_order_relaxed));
      });
      SystemAlloc.free(unsafe(addr_of(System)), ptr, align);
    })
  ),
  live : (fn(state : *Self) -> usize)(unsafe(atomic_load_size_t(addr_of(state.*.blocks), memory_order_relaxed)))
);

global_allocator :: LiveCount(blocks : atomic_size_t(usize(0)));

main :: (fn() -> unit)({
  before := unsafe(LiveCount.live(addr_of(global_allocator)));
  {
    s := `${i32(6) * i32(7)}`;
    drop(s);
  };
  after := unsafe(LiveCount.live(addr_of(global_allocator)));
  println(`balanced: ${before == after}`);
});
export(main);
```

Under `yo test --allocator debug` a heap like this one sees the tracker's own
blocks, and its count does not come back down when a block is freed: the
tracker keeps freed blocks in a quarantine to catch a write after free.

std ships four global allocators: `System` (`std/heap/system`, the C library's
heap), `Mimalloc` (`std/heap/mimalloc`, the mimalloc that ships with the
compiler), `Tlsf` (`std/heap/tlsf`, one static region) and `Debug`
(`std/heap/debug`, checks over another heap). Importing `std/heap/mimalloc`
links mimalloc into the program; it is not available on wasm targets. A root picks its heap per target with a
compile-time `cond` over `std/process`'s `platform`, importing each module in
the arm that uses it, so another target never links it:

```yo
{ println } :: import("std/fmt");
{ platform, Platform } :: import("std/process");

global_allocator :: cond(
  (platform == Platform.Linux) => {
    { Mimalloc } :: import("std/heap/mimalloc");
    Mimalloc
  },
  true => {
    { System } :: import("std/heap/system");
    System
  }
);

main :: (fn() -> unit)({
  s := `${i32(6) * i32(7)}`;
  println(&s);
});
export(main);
```

`link_bundled("mimalloc")` at a module's top level, which `std/heap/mimalloc`
uses, links the mimalloc that ships with the compiler into every program that
imports the module (its source, include directory and defines). Another name,
or mimalloc on a wasm target, is E0965.

### `Tlsf` (`std/heap/tlsf`)

The TLSF heap of [`TlsfAllocator`](#tlsfallocator-stdheaptlsf) as the process
heap, over one region the root module owns:

```yo
{ println } :: import("std/fmt");
{ Tlsf, TlsfAlloc } :: import("std/heap/tlsf");

HEAP_BYTES :: (usize(256) * usize(1024));
_HEAP :: Array(u8, HEAP_BYTES).comptime_fill(u8(0));
global_allocator :: unsafe(Tlsf(addr_of(_HEAP), report_at_exit : true));

main :: (fn() -> unit)({
  s := `${i32(6) * i32(7)}`;
  println(&s);
  n := unsafe(TlsfAlloc(HEAP_BYTES).live_blocks(addr_of(global_allocator)));
  println(`live: ${n} blocks`);
});
export(main);
```

- **The region is a static.** `_HEAP` is a zero-filled `::` array, so it lands
  in the program's zeroed data and needs no `malloc`, no mapping and no call at
  startup; the heap sets up its control block on the first allocation. Taking
  its address goes inside `unsafe(...)`.
- **The size is checked at compile time**: 64 KiB (65,536 bytes) to 4 GiB less
  17 bytes (4,294,967,279), on every target.
- **Running out is an ordinary, reproducible event.** An allocation the region
  cannot serve ends the program with a message (`out of memory: requested N
  bytes`, or the container's own), and a container's `try_` operation reports
  it, so a small region is a test of a program's behaviour at its limit.
- **Counts:** `live_blocks`, `live_bytes`, `peak_bytes`, `allocations`,
  `capacity` and `report` on `TlsfAlloc(N)`, read through
  `addr_of(global_allocator)`. With `report_at_exit : true` the report line goes
  to stderr when the process exits:
  `heap: peak 12.3 KiB of 256.0 KiB, 41 allocations, live at exit: 2 blocks / 96 bytes`.
  The line is printed by an `atexit` handler, which a `wasm32-unknown-emscripten`
  program does not run: there, call `report` at the end of `main`.
- **Thread-safe**: every call takes the heap's lock. A free of a pointer outside
  the region aborts with its message, and so does a double free, including one
  of a block that merged with a free neighbour. The check reads the block's
  header, so once a later allocation has reused that memory, a second free of
  the old pointer cannot be told from a live block and is not detected.
- **A large region costs compile time.** The compiler builds the array as a
  constant and writes it into its output: with `--backend c`, the time and the memory of
  both the compile and the C compile grow with the region. Regions of a few MiB
  are cheap; for a large heap prefer `System` or `Mimalloc`.

### `Debug` (`std/heap/debug`)

Checks and counts over any global allocator:

```yo
{ println } :: import("std/fmt");
{ Debug, DebugAlloc } :: import("std/heap/debug");
{ System, SystemAlloc } :: import("std/heap/system");

global_allocator :: Debug(System, report_at_exit : true);

main :: (fn() -> unit)({
  before := unsafe(DebugAlloc(SystemAlloc).live_blocks(addr_of(global_allocator)));
  {
    s := `${i32(6) * i32(7)}`;
    println(&s);
  };
  after := unsafe(DebugAlloc(SystemAlloc).live_blocks(addr_of(global_allocator)));
  println(`balanced: ${before == after}`);
});
export(main);
```

- **Every block is checked.** A header before the payload holds its size,
  alignment and a check word. A fresh block is filled with `0xAA` and a freed
  one with `0xDD`. A block freed twice aborts with
  `heap.Debug: a block was freed twice`, and a pointer the heap never handed
  out with `heap.Debug: free of a pointer it never handed out`. The check reads
  the header, so a pointer into unmapped memory, or a block whose memory the
  backing heap has already reused, can fault before the message.
- **It counts and never judges.** `live_blocks`, `live_bytes` (the bytes asked
  for), `peak_bytes`, `allocations` and `report` read the counts; with
  `report_at_exit : true` the report line goes to stderr at exit:
  `heap: peak 1.2 KiB, 15 allocations, live at exit: 2 blocks / 64 bytes`. It
  never calls a block a leak and never changes the exit status: module globals
  are never freed, and only the compiler knows which blocks they hold. A
  program compares the counts around a scope, as above; `yo test --allocator
  debug` is the leak check.
- **It checks your own heap.** `Debug(MyHeap(...), report_at_exit : false)`
  aborts with "the global allocator allocated through itself" when one of
  `MyHeap`'s methods allocates through the global allocator.

## Threads and async tasks

`Allocator` is two words and `Send`, so one allocator may serve several threads
as long as its own callbacks are thread-safe. Pass the `Allocator` value into
the thread and place there:

```yo
{ println } :: import("std/fmt");
{ Thread } :: import("std/thread");

Point :: struct(x : i32, y : i32);

main :: (fn() -> unit)({
  a := Allocator.global(); // any `Allocator`: it is `Send`
  t := Thread(i32).spawn(io => {
    p := Rc.new(Point(x : i32(1), y : i32(2)), alloc : .Some(a));
    p.*.x + p.*.y
  });
  println(`${t.join()}`);
});
export(main);
```

**A task is global unless its spawn places it.** The state machine of an
`io.async` task lives on the global allocator; `io.spawn(f, alloc : .Some(a))`
takes a cold future's block from `a` instead and gives it back when the task
is released. What the task creates is placed by its own creation sites, as
anywhere else.

## Writing your own allocator

From here on the page is for code that implements allocators, with raw pointers
and `unsafe(...)`. An `Allocator` is two words: a context pointer and a table of three
functions. You write neither by hand. You implement `AllocOps` (from
`std/allocator`) on your allocator's state, and a function of `Allocator` builds the value:

```yo ignore
AllocOps :: trait(
  alloc : (fn(state : *Self, size : usize, align : usize) -> ?*void),
  realloc : (fn(state : *Self, ptr : ?*void, old_size : usize, new_size : usize, align : usize) -> ?*void),
  free : (fn(state : *Self, ptr : ?*void, size : usize, align : usize) -> unit)
);
```

This is interface version 2, the calls of Zig's `std.mem.Allocator`. The
contract:

- `alloc(state, size, align)` returns a block of at least `size` bytes
  aligned to `align`, or `.None`. `align` is a power of two, at least 16.
- `realloc(state, ptr, old_size, new_size, align)` resizes a block this
  allocator's `alloc` returned for `old_size` bytes at `align`, keeping its
  first `min(old_size, new_size)` bytes. On `.None` the original block is
  untouched and still owned by the caller.
- `free(state, ptr, size, align)` releases such a block. `size` and `align`
  are the values the block was allocated (or last reallocated) with, so a
  size-class allocator, such as a pool, needs no header of its own.
- A block can be freed on another thread (an `Arc` dropped there), so an
  allocator shared across threads makes its `free` thread-safe.
- The calls may allocate: a creation without an `alloc` argument goes to the
  global allocator wherever it runs, so it never calls back into yours.
  Get memory for the blocks you hand out from `GlobalAllocator` or from a
  buffer you own, as the example below does.

Two functions build it:

| Call | Takes | Checked |
| --- | --- | --- |
| `Allocator.from(&STATE)` | a module-level binding (`::`, or `:=` without `mut`) whose type is `Sync` | The compiler rejects a local (E0912), a `mut` module-level binding (E0916) and a type that is not `Sync` (E0602). Such a state lives as long as the program, so the value and its blocks can go anywhere. |
| `Allocator.from_raw(p)` | a raw pointer to any state: a local, a field | Nothing. The state must outlive every block it hands out and every copy of the value, and must not move while either exists. |

Each implementor gets one table, which both functions share, so two values over
one state are `same`.

Your functions never see the owner prefix: `std/allocator` asks your `alloc`
for the prefix (`max(16, align)` bytes) plus what the caller wanted, aligned
to `max(16, align)`, and manages the prefix itself. A reference-counted cell
placed by an `alloc` argument carries 16 more bytes in front of the owner,
recording the cell's size and alignment for its release, so its prefix is
`max(32, align)` bytes. Implementing `AllocOps` handles raw pointers, so its
reads, writes and frees go inside `unsafe(...)`. Using an allocator, through an
`alloc` argument, needs no wrap, and neither does `Allocator.from`.

An allocator promises that every block it returns is valid memory of its own.
The compiler does not check this. The `impl` of `AllocOps` or `GlobalAlloc` may
be written inside `unsafe(...)`, `unsafe(impl(T, AllocOps(...)))`, which says so
in the code.

A counting allocator that forwards to the global allocator, over a local
state:

```yo
{ println } :: import("std/fmt");
{ AllocOps, GlobalAllocator } :: import("std/allocator");
{ memcpy } :: import("std/libc/string");

Point :: struct(x : i32, y : i32);
Counts :: struct(allocs : usize, frees : usize);

// The global allocator's aligned family serves every alignment, and is told
// the alignment again on release.
impl(
  Counts,
  AllocOps(
    alloc : (fn(state : *Self, size : usize, align : usize) -> ?*void)({
      unsafe(state.*.allocs = (state.*.allocs + usize(1)));
      GlobalAllocator.aligned_alloc(align, size)
    }),
    realloc : (fn(state : *Self, ptr : ?*void, old_size : usize, new_size : usize, align : usize) -> ?*void)(
      match(
        GlobalAllocator.aligned_alloc(align, new_size),
        .Some(q) => {
          n := cond((old_size < new_size) => old_size, true => new_size);
          unsafe(memcpy(q, ptr.unwrap(), n));
          unsafe(GlobalAllocator.aligned_free(ptr, align));
          .Some(q)
        },
        .None => .None
      )
    ),
    free : (fn(state : *Self, ptr : ?*void, size : usize, align : usize) -> unit)({
      unsafe(state.*.frees = (state.*.frees + usize(1)));
      unsafe(GlobalAllocator.aligned_free(ptr, align));
    })
  )
);

main :: (fn() -> unit)({
  mut(counts) := Counts(allocs : usize(0), frees : usize(0));
  a := unsafe(Allocator.from_raw(addr_of(counts)));
  {
    p := Rc.new(Point(x : i32(3), y : i32(4)), alloc : .Some(a));
    println(`${p.*.x}`);
  };
  println(`allocs=${counts.allocs} frees=${counts.frees}`); // allocs=1 frees=1
});
export(main);
```

`counts` lives until `main` returns, after the inner block released `p`,
which is what `from_raw` asks. A state declared at module level
(`COUNTS := …`, with atomic counters to make the type `Sync`) would use
`Allocator.from(&COUNTS)` instead, and the compiler would check it.

## The low-level `Allocator` API

These hand out or take raw pointers. Holding the pointer is legal anywhere; a
call that takes one (`realloc`, `free`, `owner_of`) goes inside `unsafe(...)`:

| Call                            | What it does                                                         |
| ------------------------------- | -------------------------------------------------------------------- |
| `Allocator.global()`            | The global allocator as an `Allocator` value.                        |
| `a.alloc(size, align)`          | `size` bytes owned by `a`, aligned to `align` (at least 16), or `.None`; `.None` too for an `align` that is not a power of two. |
| `Allocator.realloc(ptr, old_size, new_size, align)` | Resize a block through the allocator that owns it.                   |
| `Allocator.free(ptr, size, align)` | Release a block to the allocator that owns it. `.None` is a no-op.   |
| `Allocator.owner_of(ptr)`       | The allocator that owns a block.                                     |
| `a.same(b)`                     | Whether two values are the same allocator.                           |

`realloc` and `free` find the allocator through the owner prefix, so they take
no allocator; they take the size and alignment the block was allocated with,
which they pass on to it. Never pass them a pointer that did not come from
`Allocator.alloc`/`realloc`, or a size or alignment other than the block's,
and never release such a block with `GlobalAllocator.free`.

## A pool for one type: `MemoryPool`

`std/heap/pool`'s `MemoryPool(T)` is Zig's `std.heap.MemoryPool`: equal slots
for values of one type, with no header per item. `create(v)` moves `v` into a
free slot and returns its address as a `*T`; `destroy(p)` drops the value in
place and puts the slot back, and the next `create` reuses it. Both are O(1).
The items are raw pointers, so `destroy(p)` and every read of an item go inside
`unsafe(...)`:

```yo
{ println } :: import("std/fmt");
{ AllocError } :: import("std/allocator");
{ MemoryPool } :: import("std/heap/pool");

Node :: struct(value : i64, next : ?*void);

two_nodes :: (fn() -> Result(unit, AllocError))({
  mut(pool) := try(MemoryPool(Node).bounded(usize(2)));
  a := try(pool.create(Node(value : i64(1), next : .None)));
  b := try(pool.create(Node(value : i64(2), next : .Some((*void)(a)))));
  full := pool.create(Node(value : i64(3), next : .None));
  println(`${full.is_err()} ${pool.live()}`); // true 2
  unsafe(pool.destroy(b));
  unsafe(pool.destroy(a));
  .Ok(())
});

main :: (fn() -> unit)({
  match(two_nodes(), .Ok(_) => (), .Err(_) => println("out of memory"));
});
export(main);
```

| Call | What it does |
| --- | --- |
| `MemoryPool(T).new(alloc : .Some(a))` | An empty pool that grows by chunks from `a` (the global allocator without the argument): 8 slots first, then each chunk doubles the pool. |
| `MemoryPool(T).bounded(n, alloc : .Some(a))` | A pool of exactly `n` slots, taken from `a` now; it never grows. `.Err(AllocError.OutOfMemory)` when the chunk is refused. |
| `pool.create(v)` | Moves `v` into a free slot: `Result(*T, AllocError)`. `.Err(AllocError.OutOfMemory)` when a bounded pool is full or the backing allocator refuses a chunk; `v` is then dropped. |
| `pool.destroy(p)` | Drops the value at `p` and frees its slot. `p` must come from this pool's `create` and not be destroyed yet. |
| `pool.live()`, `pool.capacity()` | Items created and not destroyed; slots held, live or free. |

- **A slot is the item.** It is `size_of(T)` bytes, at least a pointer wide,
  so consecutive items sit back to back. A free slot holds the free list's
  link. Each chunk carries one small header and its allocator's owner prefix.
- **Items die before the pool.** Dropping the pool while an item is live
  panics. The drop returns every chunk to the backing allocator. Moving the
  pool does not move its items.
- **Single-threaded.** `create` and `destroy` take `&mut self`. The pool is
  `Send` when `T` is.
- **Not an `Allocator`.** A pool has no `allocator()` method, so a `Box` or a
  container cannot be placed in it.

## The origin arena: `Arena`

`std/heap/bump`'s `Arena` is a bump arena, like Rust's `bumpalo`.
`alloc(v)` copies `v` into the
arena's current chunk and returns a `&mut(T, arena)`: a reference that borrows
the arena. A `reset` while one is live is a compile error, not a panic, and so
are a move or a drop of the arena and returning a reference past the frame
that owns it. Allocation takes `&self`, so many references are live at once:

```yo
{ Arena } :: import("std/heap/bump");
{ println } :: import("std/fmt");

Token :: struct(kind : u8, len : u32, prev : Option(&Self));

main :: (fn() -> unit)({
  mut(arena) := Arena.new(Allocator.global()); // chunks come from the global allocator
  mut(round) := i32(0);
  while(round < i32(3), {
    mut(last) := Option(&Token).None;
    mut(i) := u32(0);
    while(i < u32(1000), {
      t := arena.alloc(Token(kind : u8(1), len : i, prev : last)); // a `&mut(Token, arena)`
      last = .Some(&t.*);
      i = (i + u32(1));
    });
    println(`round ${round}: ${arena.capacity()} bytes of chunks`); // 33280 in every round
    arena.reset(); // every token is gone: using `last` after this line is E0911
    round = (round + i32(1));
  });
});
export(main);
```

| Member | What it does |
| --- | --- |
| `Arena.new(backing : Allocator) -> Self` | An empty arena that takes its chunks from `backing`. It asks for no chunk before the first value. |
| `alloc(self : &Self, v : T) -> &mut(T, self)` | Copies `v` into the arena. `T` must be `TrivialDrop`: it owns nothing a reset must release (no `Drop` impl, no `Box`, `Rc`, `String` or `ArrayList` inside); otherwise E0950. |
| `alloc_list(self : &Self, n : usize, fill : T) -> &mut([T], self)` | `n` copies of `fill` (`T : Copy`) as one slice of arena memory. |
| `alloc_dropping(self : &Self, v : T) -> &mut(T, self)` | Moves `v` into the arena and records its destructor: `reset` and the drop run the recorded destructors, newest first, before they free the chunks. `T` may own anything but must be `Escapable` (it holds no borrow: the destructor runs after the call returned). A three-word record per value. |
| `capacity(self : &Self) -> usize` | The bytes of every chunk, headers included. |
| `reset(self : &mut Self)` | Runs the recorded destructors and rewinds to an empty arena that keeps one chunk as large as all of them together, so a loop of rounds of one size settles on one chunk. |

- **The borrow checker holds every reference to the arena.** A `reset`, a
  move or a `drop(arena)` while a reference from `alloc` is live is E0911
  (`` `t` borrows `arena` with `&` and is still live ``), and so is the
  arena's own scope ending while a holder keeps one. Returning one past the
  frame that owns the arena is the return rule, E0912. A reference the value
  carries in (`arena.alloc(H(r : s.as_str()))`) is held by the result, so
  `s` is not written while the result lives, and a reborrow of a reference
  stored in a holder (`last = .Some(&a.*)`) pins `a` (E0911). A reference
  copied out of an arena value through a handle (`o := b.next`, a
  `cell.get()`) borrows the arena too, after the handle's last use. Nothing
  is checked at run time.
- **No headers, no destructors.** `alloc` is a bump and a copy; nothing is
  counted. Values may point at one another, and `reset` and the drop free the
  chunks without walking them, cycles included.
- **Chunks.** The first is 4096 bytes; each later one is half as large again
  as the newest, or as large as the value needs. A refused chunk panics with
  out of memory, as `Box.new` does. The drop returns every chunk to the
  backing allocator.
- **Not an `Allocator`.** There is no `allocator()`: a `Box` or a container is
  placed in an `ArenaAllocator`, whose misuse panics at run time.
- **One thread.** The arena is neither `Send` nor `Sync`, because a value in it may be
  an `Rc`: moving it to another thread is E0602. Use one arena per thread.
- **Known gap.** Binding `t := arena.alloc(v)` in a function that takes the
  arena as `&Arena` is E0951; use the result inline or allocate in the frame
  that owns the arena.

### `TrivialDrop`: what a reset may forget

`where(T <: TrivialDrop)` is the bound of `Arena.alloc`: it admits a value that
may be forgotten without running a destructor. The marker is derived from the
type and never implemented by hand:

- plain values, raw pointers and references are `TrivialDrop`, and so is a struct,
  a tuple or an enum of such parts;
- a `Box`, an `Rc`, an `Arc`, a `String`, a collection, a type with a `Drop` impl,
  and anything that holds one are not. Neither is a closure type that is not known
  yet, a bare `Impl(...)`.

A call that binds `T` to another type is E0950.

```yo
arena_alloc :: (fn(generic(T : Type), v : T, where(T <: TrivialDrop)) -> T)(v);
main :: (fn() -> unit)({
  _n := arena_alloc(i32(1)); // an i32 owns nothing
});
export(main);
```

### Writing an arena of your own: a `&mut` result from a `&self` method

`Arena.alloc` takes `&self` and returns a `&mut`, so that one allocation does not
freeze the arena against the next. A `&mut(T, p)` result may name a `&` parameter
`p` when `p`'s type holds an `UnsafeCell` in its own storage; otherwise it is E0951
at the definition.

```yo ignore
Slots :: struct(a : i32, b : i32);
Bump :: struct(_s : UnsafeCell(Slots));
impl(
  Bump,
  alloc_a : (fn(self : &Self, v : i32) -> &mut(i32, self))({
    s := self._s.get();
    unsafe(s.*.a = v);
    &mut s.*.a
  })
);
// p := arena.alloc_a(i32(1)); q := arena.alloc_b(i32(2)); both live and written;
// arena.reset() while p is live is E0911.
```

At a call:

- The loan that the result keeps on the arena is shared, so two results and a read
  of the arena coexist. A `&mut self` method, a move or a drop of the arena while
  one is live is E0911.
- The result also holds what the other arguments hold, because the method may store
  them: `h := arena.alloc(H(r : s.as_str()))` keeps `s` frozen while `h` lives. A
  temporary argument is rejected, and a function that returns `arena.alloc(…)` over
  one of its own locals is E0912.

In its unsafe code the method promises the rest: that no two results are the same
place, that the place holds only what the call's arguments carry, and that the arena
does not read it after the call, except to run the destructor of an `Escapable`
value.

## Debugging: the leak report

`yo test --allocator debug` is the leak check: each test binary's blocks are
tracked, and a test whose body returns with a block that no module global
reaches fails (`live at exit: N blocks / M bytes`). In a program, declare
`Debug` or `Tlsf` with `report_at_exit : true` and the exit report counts the
blocks still live at exit, the ones a user allocator obtained from the global
allocator included. A test file can declare either too. A counting allocator in
front of the global one tells which subsystem a block came from.

## Cost

A creation without an `alloc` argument (a `dyn` box, an `io.async` task) pays nothing for placement: it allocates from the global
allocator directly, with no thread-local to check. Containers keep their size,
because the allocator lives in the buffer's prefix rather than in a new field.

Only a placed block pays for its owner. A global `Box` cell is its payload
alone, as Rust's is, and a zero-sized payload allocates nothing; a placed one
carries the 16-byte owner prefix in front of the payload, and the handle marks
it placed in bit 0 of its pointer. A placed `Rc`/`Arc` cell's prefix is 32
bytes (the owner and the cell's extent), and a placed container buffer's is
16.

## Limits

- **Two arenas.** `ArenaAllocator` ([The std allocators](#the-std-allocators-stdheap))
  is an `Allocator` whose misuse panics; the origin `Arena`
  ([The origin arena](#the-origin-arena-arena)) is not an `Allocator`, and its
  misuse is a compile error.
- **Over-aligned types.** `Allocator.alloc`, the containers and `Box.new` ask for
  the payload's alignment, so an allocator can serve any power of two, and a
  global `Box` of a type aligned above 16 comes from the aligned family. A
  global `Rc`/`Arc` cell is only 16-aligned, so an `Rc` or `Arc` of such a type
  must be placed. No Yo type is aligned above 16; an `extern` C type can
  be.
