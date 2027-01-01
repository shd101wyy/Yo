# `Arc(T)`: Sharing Between Threads

`Arc(T)` is a handle to a value on the heap that several threads keep alive together. It is
the [`Rc(T)`](./SHARED_OWNERSHIP.md) of threads: the same calls, with a count that is atomic.
This page says what may be shared that way, how shared state is written, and what differs
from `Rc`. `Arc` is in the prelude, so it needs no import.

```yo
{ assert } :: import("std/assert");
{ Thread } :: import("std/thread");

main :: (fn() -> unit)({
  limits := Arc.new(Array(i32, 3)(10, 20, 30));
  t := Thread(i32).spawn({ limits : Arc.clone(&limits) }(io : Io) => (limits.*(0) + limits.*(2)));
  assert(limits.*(1) == i32(20), "this thread reads the same array");
  assert(t.join() == i32(40), "and so did the other one");
});
export(main);
```

The closure takes a handle of its own in its capture list, and this thread keeps the first.
The array is dropped with the last handle, on whichever thread that happens.

## What an `Arc` may hold

`Arc(T)` asks for `T <: (Send, Sync)` ([THREAD_SAFETY.md](./THREAD_SAFETY.md)), and a type that
is not both is refused:

- `Sync`, because every handle reads the payload from its own thread.
- `Send`, because the last handle may be dropped on any thread, and the payload's `Drop` runs
  there.

As in an `Rc`, the payload may not hold a reference (E0909). An `Arc(T)` is itself `Send` and
`Sync`, so it can be captured by a thread, sent through a `Channel` and stored in another `Arc`.

`Rc`, `Weak`, `RefCell` and `Cell` are for one thread and are never `Sync`, so an `Arc` takes none
of them, nor a type that holds one. A type that is `Send` and not `Sync` goes in an
`Arc(Mutex(T))`: the lock admits one thread at a time.

A closure is judged by its value: what it captures and what its code reaches must be `Send` and
`Sync`. `Arc.new(f)` of a named function is E0602, so wrap the function in a
closure: `(g : Impl(Fn() -> i32)) = (() => f()); a := Arc.new(g);`.

## Sharing state that is written

An `Arc`'s payload is read-only through the handle, and a write is an error. Put the state behind a
lock or in an atomic ([PARALLELISM.md](./PARALLELISM.md)), and share that:

```yo
{ assert } :: import("std/assert");
{ ArrayList } :: import("std/collections/array-list");
{ Mutex } :: import("std/sync/mutex");
{ Thread } :: import("std/thread");

main :: (fn() -> unit)({
  log := Arc.new(Mutex(ArrayList(i32)).new(ArrayList(i32).new()));
  t := Thread(unit).spawn({ log : Arc.clone(&log) }(io : Io) => {
    log.*.with_lock(xs => {
      xs.push(i32(1)); // xs : &mut ArrayList(i32), while the lock is held
    });
  });
  t.join();
  assert(log.*.with_lock(xs => xs.len()) == usize(1), "pushed on the other thread");
});
export(main);
```

`Mutex(T)`, `RwLock(T)`, the `Atomic*` types and the other types of `std/sync` are values, not
handles: a copy of one is E0901, and threads share it through an `Arc`. `Channel(T)` is the
exception. It already holds an `Arc` of its queue, and `ch.clone()` is another handle to that
queue.

| You want | Use |
| --- | --- |
| threads that read one value | `Arc(T)` |
| threads that write shared state | `Arc(Mutex(T))`, `Arc(RwLock(T))`, an `Arc` of an atomic |
| to give a value to another thread | no `Arc`: move it into the thread's closure or through a `Channel` |
| a helper thread that borrows from this function | no `Arc`: `thread_scope` ([PARALLELISM.md](./PARALLELISM.md)) |

## The handle

An `Arc` is used as an `Rc` is, and [SHARED_OWNERSHIP.md](./SHARED_OWNERSHIP.md#rct-several-owners-on-one-thread)
describes each of these:

- `Arc.clone(&a)` is a second handle, and a handle used after it was moved is E0901.
- `a.*` is the payload, `a.as_ref()` lends it, and `a.field` is E0623.
- `==`, `cmp`, hashing and `${a}` use the payload; `Arc.ptr_eq(&a, &b)` asks whether two handles
  name one cell.
- `Arc.new(v, alloc : .Some(x))` places the cell in the allocator `x`, and the last handle gives
  it back to `x` on whichever thread drops it.
- `Arc.strong_count(&a)` and `Arc.weak_count(&a)` are atomic reads. Another thread may change the
  count before you look at the answer.

Cloning or dropping an `Arc` is an atomic operation, which costs more than an `Rc`'s plain
increment. Reading through the handle costs the same as through an `Rc`.

## Unwrapping and copy on write

`Arc.try_unwrap`, `Arc.get_mut` and `Arc.make_mut` are the functions of `Rc`
([there](./SHARED_OWNERSHIP.md#when-there-is-one-handle-get_mut-make_mut-try_unwrap)) for a handle that
may be the only one on any thread. Each decides that in one atomic step. An `ArcWeak.upgrade`
on another thread either comes before the step, and the cell counts as shared, or finds the payload
taken and is `.None`.

```yo
{ assert } :: import("std/assert");

main :: (fn() -> unit)({
  a := Arc.new(i32(1));
  mut(b) := Arc.clone(&a);
  Arc.make_mut(&mut b) = i32(2); // b gets a cell of its own
  assert((a.* == i32(1)) && (b.* == i32(2)), "a is unchanged");
});
export(main);
```

## Cycles

A payload that holds an `Arc` back to its own cell, directly or through a `Mutex`, is never freed
([MEMORY_SAFETY.md](./MEMORY_SAFETY.md#reference-cycles-leak)). `Arc(Mutex(Node))` with this `Node`
can leak, when two nodes name each other:

```yo
{ Mutex } :: import("std/sync/mutex");

Node :: struct(id : i32, peer : Option(Arc(Mutex(Self))));
```

Make the back edge an `ArcWeak`, `peer : ArcWeak(Mutex(Self))`, filled with `Arc.downgrade(&b)`
([WEAK.md](./WEAK.md#arcweakt-the-thread-safe-form)), or clear it under the lock before you drop
the last handle from outside. `yo test` fails a test that leaks, and a heap that reports at exit
counts what is still live ([EXPLICIT_ALLOCATORS.md](./EXPLICIT_ALLOCATORS.md#debugging-the-leak-report)).
