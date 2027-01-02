# Thread Safety

Code outside `unsafe(...)` is designed to be **free of data races**. Every shared-mutable handoff between threads goes through an audited synchronization primitive in `std/sync/`. Sharing unsynchronized state across threads is a compile error.

## The Guarantee

This is what the rules on this page are designed to give. They rest on a borrow checker that has holes ([Known Holes](#known-holes)).

> For every program that writes no `unsafe(...)` and uses only primitives from `std/`, every shared cross-thread mutable access is mediated by a synchronization primitive. The program is data-race-free under the C11 memory model.

A panic in a thread's body ends the process: no other thread runs on after it and `join` never returns one, so no thread reads data that a panicking thread left half-written.

## The Send and Sync Traits

Two marker traits answer two different questions, as in Rust:

- **`Send`**: a value of the type may be **moved** to another thread. A channel's payload and a
  spawned closure cross threads this way.
- **`Sync`**: copies of a value of the type may be **read** from several threads at once. An
  `Arc`'s payload (a `Mutex(T)`, an `AtomicUsize`, read-only data) and a module-level global
  are shared this way.

### Auto-Derivation

Both are derived for structs, enums, unions, tuples and arrays:

| A value of this type                                          | `Send`                    | `Sync`                    |
| ------------------------------------------------------------- | ------------------------- | ------------------------- |
| a primitive (`i32`, `bool`, `f64`, …)                         | yes                       | yes                       |
| a struct, enum, union, tuple or array                         | iff every field is `Send` | iff every field is `Sync` |
| a non-atomic cell (`Rc(T)`)                                   | no                        | no                        |
| an atomic object (`Arc(T)`)                                   | iff every field is `Sync` | iff every field is `Sync` |
| a raw pointer `*(T)`                                          | no                        | no                        |
| `Dyn(Trait)`                                                  | only as `Dyn(Trait, Send)`| only as `Dyn(Trait, Sync)`|
| a closure                                                     | see below                 | see below                 |

```yo
// All fields are Send and Sync → so is Point
Point :: struct(x : i32, y : i32);

// A non-atomic cell is neither — its count is not atomic
Shared :: Rc(String);

// A raw pointer is neither: nothing says who owns the pointee
Raw :: struct(p : ?*u8);
```

An atomic object's handles share one payload, so it is `Send` only when that payload is `Sync`.
The `std/sync` types are not atomic objects: they are values with explicit impls (see
[Sharing a `std/sync` value](#sharing-a-stdsync-value)). `Mutex(T)` hands `T` to one thread at a
time, so it is `Sync` whenever `T` is `Send`, and `Arc(Mutex(T))` can share a `T` that is only
`Send`.

The std types follow the same split. A type that shares its payload between threads asks for
`Sync`: `Arc(T)`, `RwLock(T)` (concurrent read guards) and `OnceLock(T)` (`get` lends `&T` to every
thread that shares the cell) need `T <: (Send, Sync)`. A type that hands its payload to one thread at a time asks
only for `Send`: `Mutex(T)` and `Channel(T)` need `T <: Send`. `OnceLock(T)` is `Send` with `T <: Send`
too; only sharing one asks `Sync`. So a type that is `Send`
but opts out of `Sync` with `impl(T, !(Sync()))` can go in a `Mutex` or through a `Channel`, but
not in an `Arc`.

`String`, `ArrayList(T)`, `HashMap(K, V)`, `HashSet(T)`, `Deque(T)` and `BTreeMap(K, V)` own their
buffers uniquely: they are values, so moving one hands over its only owner. `String` is `Send` and
`Sync`; a collection is `Send` (`Sync`) when its elements are. A `String` or an `ArrayList(String)`
moves into a `Thread(...).spawn` body, comes back through `join()`, and travels through a
`Channel(String)`; using it on the sending side after the move is E0901. An `Rc` graph stays on
its thread (Rust's rule); `Rc.try_unwrap` takes the value out of a uniquely held `Rc`, and that
value moves when it is `Send`.

### Manual Send and Sync Claims Go Inside `unsafe(...)`

A hand-written claim is one the compiler cannot check, so it is written
`unsafe(impl(MyType, Send()))` or `unsafe(impl(MyType, Sync()))`, with a `// SAFETY:` comment
explaining why the type is safe to move or share across threads. This
is how a type holding a raw pointer opts in (std's `Channel`, `Waker`), and it keeps
every such claim auditable. The rule covers every impl form: a generic impl
(`unsafe(impl(generic(T : Type), Holder(T), Send()))`) and an impl through another name for the
trait (`S :: Send; unsafe(impl(MyType, S()))`) alike.

A `Send` claim also covers the end of the value: **the value may move to another thread and be
dropped there, so its `drop` touches only state that is safe from any thread.** The compiler
checks a `drop` it can read, whatever the type claims. It cannot read a generic one, so a value
whose generic `Drop` impl is your own is dropped on another thread only when its type has the
claim:

```yo
{ Thread } :: import("std/thread");
{ AtomicI32, MemoryOrder } :: import("std/sync/atomic");
{ assert } :: import("std/assert");
g_open := AtomicI32.new(i32(0));
Slot :: (fn(comptime(T) : Type) -> comptime(Type))(struct(value : T));
impl(
  generic(T : Type),
  Slot(T),
  Drop(
    drop : (fn(self : &mut Self) -> unit)({
      _before := g_open.fetch_sub(i32(1), MemoryOrder.AcqRel);
    })
  )
);
// SAFETY: the `drop` touches one atomic counter.
unsafe(impl(generic(T : Type), where(T <: Send), Slot(T), Send()));
main :: (fn() -> unit)({
  _before := g_open.fetch_add(i32(1), MemoryOrder.AcqRel);
  s := Slot(i32)(value : i32(7));
  t := Thread(i32).spawn({ s }(io : Io) => s.value);
  assert(t.join() == i32(7), "the thread read the value and dropped the slot");
});
export(main);
```

Without the claim, the `spawn` is E0602.

## Atomic Objects vs Regular Cells

|                          | A non-atomic cell            | An atomic object                        |
| ------------------------ | ---------------------------- | --------------------------------------- |
| **Reference counting**   | Non-atomic RC (thread-local) | Atomic RC (thread-safe)                 |
| **Cross-thread sharing** | Not allowed (not Send)       | Allowed (Send and Sync when all fields are Sync) |
| **Example**              | `Rc(T)`                      | `Arc(T)`                                |

### Sharing a `std/sync` value

`Mutex(T)`, `RawMutex`, `RwLock(T)`, `Condvar`, `Barrier`, `Semaphore`, `WaitGroup`, `Once`,
`OnceLock(T)` and the `Atomic*` types are move-only values, as in Rust. Their state (the OS
primitive, the C11 atomic, the protected data) lives in a private `Box`, and every method takes
`self : &Self`: the type mutates its own interior. The protected data of `Mutex(T)`, `RwLock(T)`
and `OnceLock(T)` sits inside an `UnsafeCell`, the interior-mutability primitive the compiler
recognizes (`MEMORY_SAFETY.md`); a `Send` type holding a reference there is walled (E0909).
A copy that would leave two owners is E0901.
Threads share one through an `Arc` (`Arc(Mutex(T))`, `Arc(AtomicUsize)`): create it with
`Arc.new(...)`, give each sharer its own `Arc.clone(...)`, and capture that clone by value in
the thread's closure. `mine.*` names the shared value, and its `&Self` receiver borrows it:
`mine.*.store(...)`, `total.*.with_lock(v => ...)`, `n.*.fetch_add(...)`.

```yo
{ AtomicBool, MemoryOrder } :: import("std/sync/atomic");
{ Thread } :: import("std/thread");
{ assert } :: import("std/assert");

local_data := MyList.new(); // a value: one owner, on this thread

ready := Arc.new(AtomicBool.new(false));
mine := Arc.clone(ready); // the spawned thread's handle
t := Thread(unit).spawn({ mine }(io : Io) => {
  mine.*.store(true, MemoryOrder.Release);
});
t.join();
assert(ready.*.load(MemoryOrder.Acquire), "the thread stored true");
```

`Channel(T)` is itself a handle: it holds an `Arc` of its queue, so `ch.clone()` is another
handle on the same queue, and the queue is freed with the last one. An implicit copy is E0901
here too. A `Sender(T)` clone attaches a counted producer, and a `Receiver(T)` can be neither
cloned nor copied ([PARALLELISM.md](PARALLELISM.md)).

## Atomic Field Mutation is Forbidden in Safe Code

Writes through an `atomic object` are **compile-time errors** in safe code — field and index
assignment, and any `&mut` route into it (an argument to a `&mut T` parameter, or a method whose
receiver is `self : &mut Self`, also one that an `Arc(Dyn(...))` dispatches), whatever the callee
does with it. The error is E0919:

```yo
a := Arc.new(i32(0));
a.* = i32(5); // ERROR: cannot write to atomic object field
c := Arc.new(Counter(n : i32(0)));
c.*.bump(); // ERROR: cannot call a &mut self method on atomic object 'c'
bump_by_ten(&mut c.*); // ERROR: cannot pass a &mut argument rooted in atomic object 'c'
```

A local copy is a value, so `k := c.*; k.bump()` is fine (it mutates the copy);
`Mutex.with_lock`'s `v : &mut T` is a parameter, so the body may write through `v`; and a
`self : &Self` method, such as `Display`'s in `${c.*.n}`, is fine, because it cannot write.

This prevents the most common data-race vector — two threads writing to the same memory without synchronization. To mutate shared state, compose with the right primitive:

| Want to...                          | Use                                                       |
| ----------------------------------- | --------------------------------------------------------- |
| Share an atomic counter             | `Arc(AtomicI32)` → `counter.*.fetch_add(i32(1), ...)`     |
| Share locked mutable data           | `Arc(Mutex(T))` → `arc.*.with_lock((v) => { ... })`       |
| Share many-reader / one-writer data | `Arc(RwLock(T))` → `arc.*.with_read` / `arc.*.with_write` |
| Share immutable config              | `Arc(T)` (read-only after construction)                   |

A write inside `unsafe(...)` is exempt from this rule — that's how `std/sync/` primitives mutate their internal state after acquiring locks.

## Atomic Wrappers and MemoryOrder

`std/sync/atomic.yo` provides high-level atomic wrappers built on C11 `<stdatomic.h>`:

| Type                                                 | C backing                                                          | Use case                            |
| ---------------------------------------------------- | ------------------------------------------------------------------ | ----------------------------------- |
| `AtomicBool`                                         | `atomic_bool`                                                      | Boolean flags (closed, done, ready) |
| `AtomicI8` / `AtomicI16` / `AtomicI32` / `AtomicI64` | `atomic_schar` / `atomic_short` / `atomic_int` / `atomic_llong`    | Signed integer counters             |
| `AtomicU8` / `AtomicU16` / `AtomicU32` / `AtomicU64` | `atomic_uchar` / `atomic_ushort` / `atomic_uint` / `atomic_ullong` | Unsigned integer counters           |
| `AtomicUsize`                                        | `atomic_size_t`                                                    | Collection sizes, indices           |
| `AtomicIsize`                                        | `atomic_ptrdiff_t`                                                 | Signed indices, offsets             |

Every wrapper exposes `load`, `store`, `swap` and `compare_exchange`. Every
**integer** wrapper additionally exposes the full read-modify-write family —
`fetch_add`, `fetch_sub`, `fetch_and`, `fetch_or`, `fetch_xor`, `fetch_min`,
`fetch_max` — each returning the value held *before* the operation and
wrapping on overflow, exactly like C11 `atomic_fetch_*`. `AtomicBool` has none
of them: it is not an integer atomic.

Every method takes `self : &Self`, the receiver every `std/sync` type uses: the
C11 operation does the write, not a Yo place-write, so a shared borrow is all it
needs (Rust's `&self` on `AtomicUsize`). Only `compare_exchange`'s `expected` is
`&mut`, because a failing exchange writes the observed value back into it. An
`Atomic*` is a move-only value whose C11 atomic object lives in a private `Box`;
threads share one as `Arc(AtomicUsize)` ([above](#sharing-a-stdsync-value)).
Every operation takes an explicit `MemoryOrder`:

```yo
{ AtomicBool, AtomicI32, AtomicU32, AtomicUsize, MemoryOrder } :: import("std/sync/atomic");

flag := AtomicBool.new(false);
flag.store(true, MemoryOrder.Release);
if(flag.load(MemoryOrder.Acquire), {
  println("flag is set!");
});

counter := AtomicI32.new(i32(0));
counter.fetch_add(i32(1), MemoryOrder.Relaxed);
println(`count = ${counter.load(MemoryOrder.Acquire)}`);

// The whole read-modify-write family, on every integer atomic:
bits := AtomicU32.new(u32(0));
bits.fetch_or(u32(4), MemoryOrder.AcqRel); // set a bit
bits.fetch_and(u32(4294967291), MemoryOrder.AcqRel); // clear it again
bits.fetch_xor(u32(1), MemoryOrder.AcqRel); // flip a bit
high_water := AtomicUsize.new(usize(0));
high_water.fetch_max(usize(512), MemoryOrder.AcqRel);
```

`MemoryOrder` enum: `Relaxed`, `Acquire`, `Release`, `AcqRel`, `SeqCst`.

There is no `Consume`. C11 has it, but every production compiler promotes it
to `Acquire`, so the name promised a weaker barrier than any target actually
emits; Rust omits it for the same reason. Use `Acquire`.

An order that the operation cannot legally take — `Release` on a load,
`Acquire` on a store, `AcqRel` on either — panics rather than being silently
reinterpreted.

Each operation requires an **explicit** memory order — there is no default
`SeqCst` to avoid accidental performance cost.

`fence(order)` is also exported. It lowers to C11 `atomic_thread_fence`: where
an atomic operation's own ordering constrains accesses around *that* object, a
fence constrains every prior and subsequent memory access of the calling
thread, which is what lets a `Relaxed` store on one thread pair with a
`Relaxed` load on another.

`AtomicI32` lowers `fetch_add`/`sub`/`and`/`or`/`xor` straight to the C11
`atomic_fetch_*_explicit` generic macros — it is the only atomic type
`std/libc/stdatomic.yo` binds them for, since a `c_include` binding is keyed by
C symbol name and each macro has exactly one Yo binding. Every other type, and
`fetch_min`/`fetch_max` on all of them (C11 has no atomic min/max at all), runs
a strong compare-exchange loop over that type's
`__yo_atomic_compare_exchange_*` primitive. The loop is lock-free and yields
the same value and the same wrapping semantics; it only costs a retry under
contention.

## Mutex(T) — Closure-Scoped Locking

Every lock in `std/sync` records its holder, so misuse is a **panic** with a message naming the
API, on every platform, never the OS primitive's undefined behaviour: locking a mutex again from
the thread that holds it, unlocking from another thread, `Condvar.wait_with(m, v)` without holding `m`,
and a `Once` initializer that re-enters its own `Once` all trap.
`try_with_lock` answers `.None` for the holder on
Windows too, where the underlying `CRITICAL_SECTION` would have recursed.

`Mutex(T)` wraps protected data inside the lock. Access is granted through a closure:

```yo
{ Mutex } :: import("std/sync/mutex");

counter := Mutex(i32).new(i32(0));

// Thread-safe mutation via with_lock
counter.with_lock(v => {
  v.* = (v.* + i32(1));
});

// Return values propagate through with_lock
new_value := counter.with_lock(v => (v.* + i32(1)));
```

A `Mutex(T)` is a move-only value; to lock it from several threads, share it as
`Arc(Mutex(T))` and give each thread its own `Arc.clone(...)`:

```yo
{ Mutex } :: import("std/sync/mutex");
{ Thread } :: import("std/thread");

total := Arc.new(Mutex(i32).new(i32(0)));
mine := Arc.clone(total);
t := Thread(unit).spawn({ mine }(io : Io) => {
  mine.*.with_lock(v => {
    v.* = (v.* + i32(1));
  });
});
t.join();
```

The closure receives `v : &mut T` — a **second-class reference** that:

- Can read and write through `v`
- Cannot be stored in a struct field
- Cannot be returned from the closure
- Cannot be captured by a `Send` closure

This is structurally guaranteed by the compiler, so the lock window cannot escape the closure scope. There is no user-visible guard type or lifetime to manage.

Unlock is automatic — a private unlocker object releases the lock when the closure returns, guaranteeing structured unlock pairing.

**Re-entrant locking panics.** Calling `with_lock` from inside another `with_lock` on the same mutex, on the same thread, panics with `Mutex: locked again by the thread that already holds it` on every platform, where Rust's `std::sync::Mutex` may deadlock or panic. Yo does not provide a reentrant mutex.

**Waiting on a `Condvar`** releases the mutex while the thread is parked, so the wait takes the value that the body was lent: `cv.wait_with(m, v)`, or `cv.wait_timeout_with(m, v, timeout)` with a deadline. Another thread may change or replace the value in the meantime. A reference into it that was taken before the wait and is used after it is therefore E0911; `v` itself is good again when the wait returns. A `v` that is not the value of `m` panics.

```yo
{ Mutex } :: import("std/sync/mutex");
{ Condvar } :: import("std/sync/condvar");

wait_until_ready :: (fn(m : &Mutex(bool), cv : &Condvar) -> unit)(
  m.with_lock({ &m, &cv }(ready) => {
    // A wake may be spurious: check the condition again.
    while(!ready.*, {
      cv.wait_with(m, ready);
    });
  })
);
```

On one thread, the closure-scoped counterpart is `RefCell(T)` (`std/sync/refcell`): `with` and `with_mut` check exclusivity at run time and panic on a conflict instead of blocking. A `RefCell` is `Send` when `T` is and never `Sync`, so `Arc(RefCell(T))` is rejected: across threads, use `Arc(Mutex(T))`.

For a `Copy` value (a counter, a flag) that is only read and replaced, `Cell(T)` (`std/sync/cell`) is lighter: `get`/`set`/`replace`/`take` copy the value in and out, nothing is lent, and nothing can panic. A `Cell` is `Send` when `T` is and never `Sync`, so `Arc(Cell(T))` is rejected too: across threads, use an atomic.

## Module-Level Globals

A module-level runtime binding (`name := init` or `(name : T) = init` outside any function) is
one static that every thread shares. It is immutable, Rust's `static`, unless its name is
wrapped in `mut(...)` (`mut(name) := init`, `(mut(name) : T) = init`, also inside
`thread_local(...)`), which makes it Rust's `static mut`. Writing an immutable global is
E0917; lending a `mut(...)` global, or a place under it, to a call is E0916 (read it into a
local first). The [error reference](ERROR_DIAGNOSTICS.md) has the details. In safe code:

- a closure that runs on another thread (a `Thread.spawn` body, a pool task, a
  `spawn_blocking` callback — anything bound to `Impl(FnOnce(...), Send)`, `Impl(Fn(...), Send)` or `Impl(Fn(...), Sync)`)
  may not reach a global whose type is not `Sync`, directly or through any function it calls. A
  global is shared by every thread, so sharing is the question. A non-atomic
  reference-counted global (an `Rc`) stays legal for the main
  thread, but reading a field through such a handle updates a reference count, so no other
  thread may touch it;
- a `Sync` value global (a scalar or a struct with no reference inside) that is WRITTEN
  anywhere — assigned, the root of a field or index store, or handed to a `&mut` parameter
  whose callee writes through it — is a mutable static, and a closure that runs on another
  thread may not reach it. Written and read on one thread only, it is an ordinary global; read
  from every thread and never written, it is a shared constant. The error lands on whichever
  of the two sites the compiler sees second and names the other.

"Any function it calls" includes the code that runs implicitly: a destructor runs wherever its
value dies, so a value that dies on the thread (a capture, a value received from a `Channel`,
the payload of a `Dyn(..., Send)`) brings its `Drop` impl's reach with it, and a std function
(`xs.contains(&k)`, `println(&a)`) brings the reach of the user trait impls it calls. std's own
globals are its audited base. A type whose `Drop` impl is generic and defined outside std may
not die on another thread: its `drop` is specialized after the check runs, so what it reaches
cannot be judged.

A call through a trait object has no body at the call, so the vtable is checked where the
`Dyn` is made. A `Dyn(..., Send)` or `Dyn(..., Sync)` may be used on another thread, so none of
its methods may reach such a global, wherever it is made. A `dyn(...)` without either marker
made in code that runs on another thread is held to the same rule, since that thread can call
it: every method of its vtable counts, called or not.

```yo
LIMIT :: i32(5); // a constant: fine from any thread
hits := AtomicI32.new(i32(0)); // an atomic: Sync shared state, fine
(thread_local(mut(scratch)) : i32) = i32(0); // per-thread mutable state: fine
mut(g) := ArrayList(i32).new(); // fine on the main thread only
fill :: (fn() -> unit)({
  g.push(i32(1));
});
Thread(unit).spawn(io => {
  fill();
}); // ERROR: the closure calls fill, which reaches g
(mut(counter) : i32) = i32(0);
bump :: (fn() -> unit)({
  counter = (counter + i32(1));
}); // fine on its own...
Thread(i32).spawn(io => counter); // ERROR: ...but another thread reads counter
```

## Functions and Closures Across Threads

A function value is `Send` when **what it captures** is `Send` and **what its code reaches**
obeys the global rules above; it is `Sync` when what it captures is `Sync` and its code obeys
the same rules. A closure that **borrows** its captures (a literal passed to a borrowing
parameter, whose captures stay in the caller's frame) is never `Send`. Its type cannot answer this: two functions of one signature share
the type, and a closure that captures nothing still runs code. So the compiler judges the value
wherever it can see it:

- **Spawn and task bodies.** A closure literal written straight into a `Send` slot (a
  `Thread.spawn` body, a pool task, a `spawn_blocking` callback) is checked where it is
  written.
- **Function values passed in.** A named function or a closure passed to an
  `Impl(Fn(...), Send)` parameter is judged at the call.
- **Generic bounds.** A function bound to a `where(T <: Send)` or `where(T <: Sync)` parameter
  is judged too: `Arc.new(f)` (both), `Channel(type_of(f))`, a generic `g(f)`.
- **Captured functions.** A closure captured by another thread's closure is judged by the
  captured value.
- **`Sync` slots.** An `Impl(Fn(...), Sync)` parameter runs the same checks for `Sync`: a
  closure over an `Rc` is not `Sync`, and neither is one whose code reaches a non-`Sync` global.

A bare `fn(...)` type whose value the compiler cannot see is **not `Send`**: a struct field, a
collection element, a `Channel(fn() -> unit)` payload, or a plain local `f := count` captured by
another thread's closure. `Impl(Fn(...), Send)` is the function type that carries the promise:
write `(f : Impl(Fn(Io) -> unit, Send)) = count`. A value is checked once, where it is
converted into that type (an argument, a return, a declared binding).

```yo
mut(g) := ArrayList(i32).new(); // main thread only
hits := AtomicI32.new(i32(0));
fill :: (fn(io : Io) -> unit)({
  g.push(i32(1));
});
count :: (fn(io : Io) -> unit)({
  hits.fetch_add(i32(1), MemoryOrder.AcqRel);
  ();
});
Thread(unit).spawn(count); // fine: count reaches only an atomic
Thread(unit).spawn(fill); // ERROR: fill's code reaches g
(k : Impl(Fn() -> unit)) = (
  () => {
    g.push(i32(2));
  }
);
a := Arc.new(k); // ERROR: k's code reaches g
Holder :: struct(f : (fn(io : Io) -> unit));
h := Holder(f : count);
Thread(unit).spawn((io : Io) => {
  (h.f)(io);
}); // ERROR: Holder has a bare fn field
```

## Negative Impls — Opting Out of Send and Sync

A type that would auto-derive `Send` or `Sync` can explicitly opt out with `!(Send)` / `!(Sync)`:

```yo
impl(MyHandle, !Send()); // MyHandle is NOT Send, regardless of fields
impl(MyHandle, !Sync()); // nor Sync
```

The impl counts wherever it stands in the module, above or below the uses of the type. A type that holds a `MyHandle` is neither `Send` nor `Sync`.

This is used by the standard library for:

- **`JoinHandle(T)`** — the async task handle lives on the spawner's event-loop thread
- **`Io`** — the async runtime is per-thread

Both declare `!(Send())` and `!(Sync())`. Negative impls need **no** `unsafe(...)` — they are restrictive (removing a capability), never permissive.

A negative impl stands in the module that declares the type; anywhere else it is E0641. Other modules may use the type without importing yours, so they would not know of the impl. To opt out a type of another module, hold it in a struct of your own and write the impl for that struct:

```yo
{ String } :: import("std/string");
LocalName :: struct(text : String);
impl(LocalName, !Send());
```

## Field Visibility — `_`-Prefix Convention

Fields whose names start with `_` are private to the **file and directory** that defines the containing type:

```yo
// In std/sync/mutex.yo:
Mutex :: (fn(comptime(T) : Type, where(T <: Send)) -> comptime(Type))(
  struct(_state : Box(_MutexState(T)))
);
```

User code **cannot** access `mutex._state`, and so cannot reach the `_value` and `_core` inside it — the compiler rejects cross-directory `_`-prefixed field access. This closes the synchronized-interior read hole (reading `mutex._value` without acquiring the lock).

Same-directory access is allowed — `std/sync/` files access each other's `_`-prefixed internals.

Non-`_`-prefixed fields (like `arc.*`) are readable but not writable in safe code (see Atomic Field Mutation above).

## Trust Boundary

| Layer                      | What's Trusted                                 | What's Enforced                                                                                                                                      |
| -------------------------- | ---------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------- |
| **User code** (no `unsafe(...)`) | Nothing                                        | All cross-thread sharing goes through `std/sync/` primitives. Manual Send and Sync impls rejected. Atomic-object writes rejected (field and index assignment, `&mut` arguments, `&mut self` receivers). Non-Send captures rejected. A function value crossing threads is judged by what it captures and what its code reaches; a bare `fn` field or payload is not Send. |
| **`std/` bodies** | Their own module-level globals are synchronized (`std/log` under a mutex, the environment that `std/env` reads and writes and the html tables each under a lock); a `Drop` impl only frees storage and drops its elements | The check follows every call a std body makes, so a user trait impl or closure std calls on a thread is checked like user code, and the elements a std container drops are checked through its type arguments. |
| **`std/sync/`** | Primitive bodies implement contracts correctly | Manual Send and Sync impls require `// SAFETY:` comments. Each `std/sync` type (an OS primitive, a C11 atomic or a raw pointer in a private `Box`) opts in with them; any other atomic object must have `Sync` fields. |
| **Codegen runtime**        | Atomic RC ops use correct memory ordering      | C11 `atomic_fetch_add_explicit(..., relaxed)` for increment, `atomic_fetch_sub_explicit(..., acq_rel)` for decrement.                                |
| **`extern("c", ...)`**     | C functions are reentrant-safe                 | Out of scope — same audit boundary as the memory-safety pass.                                                                                        |

## What's Not Covered

- **Deadlock prevention** — same as Rust. Lock ordering is the user's responsibility.
- **`AtomicPtr(T)`** — there is no generic atomic pointer. Every use of the pointer it held would go inside `unsafe(...)`.
- **Races inside `unsafe(...)`** and inside the C code you call. ThreadSanitizer finds the ones that a run reaches: `YO_TEST_SANITIZE=thread yo test` (on Linux and macOS). Yo's own CI runs its thread tests that way.

## Known Holes

No hole in the thread rules on this page is known. They rest on the borrow checker, which has
known holes of its own ([MEMORY_SAFETY.md](MEMORY_SAFETY.md#what-this-doesnt-guarantee)): a
program that reaches one can race.

## See Also

- [PARALLELISM.md](./PARALLELISM.md) — Thread, ThreadPool, and Channel API
- [MEMORY_SAFETY.md](./MEMORY_SAFETY.md) — memory safety pass
