# Arc(T) — Shared Ownership with Atomic Reference Counting

`Arc(T)` provides shared ownership of a single value via atomic reference counting.
`Arc` is defined
in `std/prelude.yo` as a newtype over an atomically counted cell, so `Arc` and
`Arc.new(...)` are available everywhere through the prelude. `Arc(T)` itself requires
`T <: (Send, Sync)`, which keeps `Arc` from laundering non-thread-safe values into a
thread-shareable wrapper. Each bound has its own reason:

- `Sync`: every handle reads the payload from its own thread.
- `Send`: the last handle may be dropped on any thread, and the payload's `Drop` runs there
  (as Rust's `Arc<T>: Send + Sync` needs `T: Send + Sync`).

The payload need not be `Acyclic`, as in Rust. A cycle of `Arc` handles leaks: see
[Cycles](#cycles).

`Arc(T)` is itself `Send` and `Sync` under the same bound. The prelude states both impls
explicitly: a closure payload (`Arc(Impl(Fn() -> unit))`) is `Sync` only by value, through its
captures, which the type-level derivation cannot see.

## Definition

```yo
Arc :: (fn(comptime(V) : ?Sized) -> comptime(Type))(
  newtype(_cell : __yo_atomic_cell(V))
);

impl(
  generic(V : Type),
  Arc(V),
  new : (fn(value : V, (alloc : Option(Allocator)) ?= .None, where(V <: (Send, Sync, Escapable))) -> Arc(V))(
    ...
  )
);
```

`alloc : .Some(a)` places the cell in the allocator `a`. The default, `.None`,
places it on the global allocator (see [Placing the cell](#placing-the-cell)).

## When to use `Arc`

- Use `Arc(T)` when you want to share **one existing value** across threads or closures.
- To share **your own type**, write a plain `struct` and share it as `Arc(YourType)`; give it interior mutability with a `Mutex(T)`, an `RwLock(T)` or an atomic.
- To **transfer** a value to another thread rather than share it, move it: a `Send` value moves
  into a spawned closure or through a `Channel`. An `Rc` graph is thread-local (Rust's rule);
  `Rc.try_unwrap` takes the value out of a uniquely held `Rc`. A `String` or a collection
  of `Send` elements is `Send`, so it moves to the other thread by value.
- `Arc(T)` only accepts child types that are both `Send` and `Sync`. An `Rc(T)` is
  neither. A type that is `Send` but not `Sync` (one that opts out
  with `impl(T, !(Sync()))`) goes in a `Mutex(T)` instead, which serializes access.
- `Arc.new(f)` of a function value (a closure or a named function) is judged by the value: what it
  captures and what its code reaches must be `Send` and `Sync`
  ([THREAD_SAFETY.md](./THREAD_SAFETY.md)).

The `std/sync` primitives are values, not handles, as in Rust: `Mutex(T)`,
`RwLock(T)`, the `Atomic*` types and the other locks keep their state in a
private `Box`, so a copy is E0901 and threads share one through an `Arc`. Create
it with `Arc.new(...)` and give each sharer its own `Arc.clone(...)`.
`Channel(T)` is the exception: it already holds an `Arc` of its queue, and
`ch.clone()` is another handle on it.

If you need shared mutable state, put it behind one of those primitives and
share that: `Arc(Mutex(State))`, an `Arc(RwLock(State))`, or an `Arc` of an
atomic.

## Basic usage

### Creating an Arc

```yo
value := Arc.new(i32(42));
same := Arc(i32).new(i32(42));
```

### Placing the cell

`Arc.new(value, alloc : .Some(a))` allocates the cell from the allocator `a`. The last handle's drop frees the cell through `a`, on
whichever thread drops it. Without `alloc`, the cell is on the global allocator
([EXPLICIT_ALLOCATORS.md](./EXPLICIT_ALLOCATORS.md)). As with `Box.new`, the cell calls `a`'s
`alloc` directly:

```yo
// `alloc_a` is any `Allocator` value, e.g. `Allocator.global()`.
shared := Arc.new(i32(42), alloc : .Some(alloc_a));
```

### Dereferencing

Access the inner value with `.*`, which yields borrowed access:

```yo
value := Arc.new(i32(42));
copied := value.*;
assert(copied == i32(42), "inner value is 42");
```

A payload member is reached through `.*`: `value.*.field`, `value.*.method()`.
`.` alone reads only the `Arc`'s own members (`value.field` is E0623).
`value.as_ref()` lends the whole payload as a `&T`, for a `&T` parameter
(`Arc.as_ref(value)` is the same call through the type).

### Copying

`Arc.clone(a)` makes a second handle: it increments the reference count and keeps sharing the
same value. A second handle is spelled, as in Rust: an implicit copy whose source is
used again is E0901, whose note names `Arc.clone(a)`, and a handle's last use moves it. `Arc(T)` is `Clone` for every `T`, and its clone is always a second
handle (`a.clone()` is the same call); a deep copy of the value is spelled
`Arc.new(a.*.clone())`.

```yo
a := Arc.new(i32(42));
b := Arc.clone(a);
c := Arc.clone(b);

assert(a.* == b.*, "same shared value");
assert(b.* == c.*, "same shared value");
```

### Comparing, ordering and hashing

`Arc(T)` is `Eq`, `Ord` and `Hash` by its payload, and `Display` and `Debug`
like every handle ([TRAITS.md](./TRAITS.md#dereference)): `a == b` on two
handles is true when their payloads are equal, whether they name one cell or
two; `a.cmp(&b)` is the payloads' `cmp`; an `Arc` keys a `HashMap` or a
`HashSet` by what it holds; and `${a}` prints the payload.

```yo
a := Arc.new(i32(42));
b := Arc.new(i32(42));
assert(a == b, "two cells, equal payloads");
assert(a > Arc.new(i32(41)), "ordered by the payload");
println(`${a}`); // 42
```

### Cross-thread sharing

```yo
{ Thread } :: import("std/thread");

shared := Arc.new(i32(42));

t := Thread(unit).spawn({ shared : Arc.clone(shared) }(io) => {
  assert(shared.* == i32(42), "thread sees shared value");
});

t.join();
assert(shared.* == i32(42), "main still sees shared value");
```

### Unwrapping and copy-on-write

An `Arc`'s payload is read-only through the handle: a write through it is
rejected in safe code, and shared mutation goes through an `Arc(Mutex(T))`,
an `Arc(RwLock(T))` or an atomic. `Arc(RefCell(T))` is rejected, because a
`RefCell` is never `Sync`. Three doors prove the handle is the only one, as
Rust's do:

- **`Arc.try_unwrap(h)`** consumes the handle and returns `.Ok(payload)` when
  no other handle exists on any thread (the cell is freed), else `.Err(h)`.
- **`Arc.get_mut(&mut h)`** is `.Some(&mut T)`, a reference into the cell,
  when no other `Arc` or `ArcWeak` shares it on any thread, and `.None`
  otherwise; it never clones. Rust's `Arc::get_mut`.
- **`Arc.make_mut(&mut h)`** (`T <: Clone`) is the payload, written: a shared
  payload is first cloned into a fresh cell that `h` alone holds. When only
  `ArcWeak` handles share the cell, the payload moves to a fresh cell
  without a clone, and the `ArcWeak` handles upgrade to `.None` afterwards.
  The fresh cell is in the old cell's allocator.

All three decide uniqueness in one atomic step, Rust's compare-and-swap of the
strong count from 1 to 0, so an `ArcWeak.upgrade` on another thread either
lands before it, and the handle counts as shared, or finds the cell taken
and returns `.None`.

```yo
a := Arc.new(i32(1));
mut(b) := Arc.clone(a);
Arc.make_mut(&mut b) = i32(2); // b gets a cell of its own
assert((a.* == i32(1)) && (b.* == i32(2)), "a is unchanged");
```

Safe code can call `Arc.try_unwrap` only: the compiler rejects `Arc.get_mut` and
`Arc.make_mut` there, as calls that may write through an atomic object.

## Choosing a tool

| Need                                  | Preferred tool            |
| ------------------------------------- | ------------------------- |
| Share one existing value              | `Arc(T)`                  |
| Share state that is written           | `Arc(Mutex(T))`, an atomic |
| Hand a `Send` value to another thread | a move (spawn, `Channel`) |

## Semantics

- **Atomic RC**: `Arc` uses atomic increment/decrement operations, and `Arc.strong_count(&a)` reads
  the count with an atomic load ([SHARED_OWNERSHIP.md](./SHARED_OWNERSHIP.md#reading-the-count)).
- **Shared ownership**: `Arc.clone(a)` shares the underlying allocation; an implicit copy of a
  handle whose source is used again is E0901.
- **Borrowed deref**: `.*` gives borrowed access to the wrapped value.
- **Drop behavior**: when the last reference is dropped, the inner value is dropped and the allocation is freed.
- **Closure capture**: a closure that captures an `Arc` moves the handle in; one that needs its
  own handle while the caller keeps reading lists it, `{ a : Arc.clone(a) }(...) => ...`.

## Cycles

Yo has no cycle collector ([Memory Safety](MEMORY_SAFETY.md#reference-cycles-leak)). A payload that holds an `Arc` back to its own
cell, directly or through a `Mutex`, closes a cycle whose counts never reach zero, and the cells
stay allocated until the process exits, as they would in Rust:

```yo
{ Mutex } :: import("std/sync/mutex");

Node :: struct(id : i32, peer : Option(Arc(Mutex(Self))));

a := Arc.new(Mutex(Node).new(Node(id : i32(1), peer : .None)));
b := Arc.clone(a);
a.*.with_lock(v => {
  v.peer = .Some(Arc.clone(b)); // a -> mutex -> node -> a: this cell is never freed
});
```

Break the cycle by clearing a back edge (`v.peer = .None` under the lock) before the last handle
that reaches it is dropped, or make the back edge an `ArcWeak` (`peer : ArcWeak(Mutex(Self))`,
filled with `Arc.downgrade(&b)`): it does not keep the payload alive, so the cell is freed with its
last `Arc` ([WEAK.md](./WEAK.md#arcweakt-the-thread-safe-form)). Declare a `Tlsf` or `Debug` heap with `report_at_exit : true` to see a
leaked cycle: the exit report counts the blocks still live
([EXPLICIT_ALLOCATORS.md](./EXPLICIT_ALLOCATORS.md#debugging-the-leak-report)).

## Related docs

- `docs/en-US/PARALLELISM.md` — thread and thread-pool model
