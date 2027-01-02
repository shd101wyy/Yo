# Thread Safety

This page says how threads share data in Yo and what the compiler rejects. How to start
threads and send values between them is in [PARALLELISM.md](./PARALLELISM.md).

The rules are designed to give this guarantee: a program without `unsafe(...)` has **no data
race**. Two threads reach the same changeable data only through a type of `std/sync`, and every
other way is a compile error.
The rules rest on the borrow checker, which is tested and not proved
([MEMORY_SAFETY.md](./MEMORY_SAFETY.md#what-this-doesnt-guarantee)).

## Sharing Data

An `Arc` shares one value between threads, and a `Mutex` in it lets them change the value, one at a
time:

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
{ Mutex } :: import("std/sync/mutex");
{ Thread } :: import("std/thread");

main :: (fn() -> unit)({
  total := Arc.new(Mutex(i32).new(i32(0)));
  mut(threads) := ArrayList(Thread(unit)).new();
  for(i32(1) ..= i32(4), i => {
    mine := Arc.clone(&total); // each thread gets a handle of its own
    threads.push(
      Thread(unit).spawn({ mine, i }(io : Io) => {
        mine.*.with_lock(v => {
          v.* = (v.* + i);
        });
      })
    );
  });
  for(threads.iter(), t => t.*.join());
  println(`${total.*.with_lock(v => v.*)}`); // 10
});
export(main);
```

| To share | Use |
| --- | --- |
| data that nobody changes | `Arc(T)` |
| data that is changed under a lock | `Arc(Mutex(T))`: `m.*.with_lock(v => …)` |
| data that is read often and changed rarely | `Arc(RwLock(T))`: `l.*.with_read(v => …)`, `l.*.with_write(v => …)` |
| a counter or a flag | `Arc(AtomicI32)`, `Arc(AtomicBool)`, … |
| a value that is made once, at the first use | `Arc(OnceLock(T))`: `c.*.get_or_init(() => …)` |
| values that go from one thread to another | `Channel(T)`, without an `Arc` ([PARALLELISM.md](./PARALLELISM.md#channel---inter-thread-communication)) |

The payload of an `Arc` is read-only, because other threads may read it at the same moment. In
safe code, an assignment through the handle is E0919, and so is every `&mut` to the payload or a part of it: an
argument, a `&mut Self` method (also one of a trait object), or a `for` over `&mut`. The function that gets the
`&mut` may only read; the error is the same, and its parameter should be `&T`:

```yo ignore
a := Arc.new(Counter(n : i32(0)));
a.*.n = i32(5); // error: the payload of an `Arc` is read-only
a.*.bump(); // error: `bump` takes `self : &mut Self`
println(`${a.*.n}`); // reading is fine
```

## `Send` and `Sync`

Two traits without methods say what may cross:

- **`Send`**: a value of the type may **move** to another thread.
- **`Sync`**: several threads may **read** one value of the type at the same time.

The compiler works them out from the parts of a type:

| Type | `Send` | `Sync` |
| --- | --- | --- |
| a number, `bool`, `String` | yes | yes |
| a struct, enum, tuple or array | when every field is | when every field is |
| `ArrayList(T)`, `HashMap(K, V)` and the other collections | when the elements are | when the elements are |
| `Rc(T)` | no: its count is not atomic | no |
| `Arc(T)`, where `T` is `Send` and `Sync` | yes | yes |
| `Cell(T)`, `RefCell(T)` | when `T` is | no |
| `Mutex(T)`, `Channel(T)` | when `T` is `Send` | when `T` is `Send` |
| `RwLock(T)` | when `T` is `Send` and `Sync` | the same |
| `OnceLock(T)` | when `T` is `Send` | when `T` is `Send` and `Sync` |
| an atomic | yes | yes |
| `Dyn(Trait)` | only as `Dyn(Trait, Send)` | only as `Dyn(Trait, Sync)` |
| a raw pointer | no | no |
| `Io`, `JoinHandle(T)`: they belong to one event loop | no | no |
| a function or a closure | [below](#functions-and-closures) | [below](#functions-and-closures) |

They are checked where a value crosses: a capture and the result of a thread, a pool task or
`spawn_blocking` has to be `Send`, and so has the payload of a `Channel` or a `Mutex`. The payload of an
`Arc` has to be both, because every handle reads the same value. A type that fails is E0602:

```yo expect=E0602
{ RefCell } :: import("std/sync/refcell");

main :: (fn() -> unit)({
  // Two threads could borrow the cell at the same time. Use a `Mutex`.
  _shared := Arc.new(RefCell(i32).new(i32(1)));
});
export(main);
```

`Mutex(T)` asks less of `T` than `Arc(T)` does: it lets in one thread at a time, so a
`Mutex(RefCell(i32))` can be shared.

### Opting out

A type that must stay on its thread says so, and a type that holds one stays too:

```yo
{ String } :: import("std/string");

WindowHandle :: struct(title : String);
impl(WindowHandle, !Send());
impl(WindowHandle, !Sync());
```

Such a negative impl stands in the module that declares the type (E0641). For a type of another
module, wrap it in a struct of your own.

### Opting in

A type with a raw pointer is neither. When you know that it is safe, say so inside `unsafe(...)`, and
write down why:

```yo
Buffer :: struct(_ptr : ?*u8, _len : usize);
// SAFETY: the buffer has one owner, and nothing else keeps its pointer.
unsafe(impl(Buffer, Send()));
```

The claim covers the end of the value too: it may be dropped on the other thread, so its `drop` may
touch only what is safe from any thread. For a generic type with a generic `Drop` impl of your own, the
compiler cannot check that `drop`. Such a value crosses only when its type has the claim, also when every
field is `Send`:

```yo
{ println } :: import("std/fmt");
{ Thread } :: import("std/thread");
{ AtomicI32, MemoryOrder } :: import("std/sync/atomic");

open := AtomicI32.new(i32(1));
Slot :: (fn(comptime(T) : Type) -> comptime(Type))(struct(value : T));
impl(
  generic(T : Type),
  Slot(T),
  Drop(
    drop : (fn(self : &mut Self) -> unit)({
      _before := open.fetch_sub(i32(1), MemoryOrder.AcqRel);
    })
  )
);
// SAFETY: the `drop` touches one atomic counter.
unsafe(impl(generic(T : Type), where(T <: Send), Slot(T), Send()));

main :: (fn() -> unit)({
  s := Slot(i32)(value : i32(7));
  t := Thread(i32).spawn({ s }(io : Io) => s.value);
  println(`${t.join()} ${open.load(MemoryOrder.Acquire)}`); // 7 0
});
export(main);
```

Without the claim, the `spawn` is E0602.

## The Types of `std/sync`

All of them but `Channel` are move-only values, and all their methods take `&self`. Share one as an
`Arc`, and give each thread its own `Arc.clone(...)`. Each has a module of its own
(`std/sync/mutex`), and `import("std/sync")` has all but `Cell`.

| Type | Methods |
| --- | --- |
| `Mutex(T)` | `with_lock(f)`; `try_with_lock(f)`, `.None` when it is locked |
| `RwLock(T)` | `with_read(f)` for many threads at once, `with_write(f)` for one; `try_with_read`, `try_with_write` |
| `Condvar` | `wait_with(&mutex, v)`, `wait_timeout_with(&mutex, v, limit)`, `notify_one()`, `notify_all()` |
| `OnceLock(T)` | `get_or_init(f)`, `get()` |
| `Once` | `call_once(f)`, `is_done()` |
| `Semaphore` | `with_permit(f)`, `acquire()`, `try_acquire()`, `release()`: at most `n` threads at a time |
| `Barrier` | `wait()`: until `n` threads have arrived |
| `WaitGroup` | `add(n)`, `done()`, `wait()`: until the count is 0 |
| `RawMutex` | `lock()`, `unlock()`, `try_lock()`: a lock without data |
| `AtomicI32`, `AtomicBool`, … | [below](#atomics) |
| `RefCell(T)`, `Cell(T)` | for one thread ([SHARED_OWNERSHIP.md](./SHARED_OWNERSHIP.md)) |

These block the whole thread while they wait, and with it every async task on it. Between tasks, use
`std/async/mutex` and `std/async/channel`
([ASYNC_AWAIT.md](./ASYNC_AWAIT.md#channels-and-locks-between-tasks)).

### `Mutex`

`with_lock` lends the data to a closure, as `v : &mut T`, and returns what the closure returns. The lock
is released when the closure ends, also by an early `return`. The reference cannot leave the closure, so
no code can reach the data without the lock.

- Locking a mutex again on the thread that holds it **panics**:
  `Mutex: locked again by the thread that already holds it`. The same holds for the other locks: a wrong use is
  a panic with a message, on every system.
- There is no poisoning as in Rust. A panic ends the process, so no thread sees data that was left
  half-changed.
- Nothing prevents a deadlock of two locks that two threads take in different orders. Take them in
  one order everywhere.

An `RwLock` lets readers in while other readers hold it, even when a writer waits. If reading
never pauses, the writer never gets in.

### Waiting for a condition

A `Condvar` puts a thread to sleep until another one reports a change. The condition itself is data under a
`Mutex`, and it is checked in a loop, because a thread may wake without a reason:

```yo
{ println } :: import("std/fmt");
{ Mutex, Condvar } :: import("std/sync");
{ Thread } :: import("std/thread");

Shared :: struct(ready : Mutex(bool), changed : Condvar);

main :: (fn() -> unit)({
  s := Arc.new(Shared(ready : Mutex(bool).new(false), changed : Condvar.new()));
  mine := Arc.clone(&s);
  t := Thread(unit).spawn({ mine }(io : Io) => {
    mine.*.ready.with_lock(r => {
      r.* = true;
    });
    mine.*.changed.notify_one();
  });
  s.*.ready.with_lock({ s : Arc.clone(&s) }(r) => {
    while(!r.*, {
      s.*.changed.wait_with(&s.*.ready, r); // releases the lock while it sleeps
    });
  });
  println("ready");
  t.join();
});
export(main);
```

The wait takes `r`, the `&mut T` that `with_lock` gave, because another thread may change or replace the
value in the meantime. So a reference into the value that is taken before the wait and used after it is E0911:
take it again. `r` itself is good when the wait returns. A `v` that is not the value of the mutex panics.

## Atomics

An atomic is one number or flag that several threads read and change without a lock: `AtomicBool`,
`AtomicI8` to `AtomicI64`, `AtomicU8` to `AtomicU64`, `AtomicUsize` and `AtomicIsize`.

```yo
{ println } :: import("std/fmt");
{ AtomicI32, MemoryOrder } :: import("std/sync/atomic");
{ ThreadPool, spawn } :: import("std/thread");

main :: (fn() -> unit)({
  hits := Arc.new(AtomicI32.new(i32(0)));
  pool := ThreadPool.new(usize(4));
  for(i32(0) .. i32(1000), _i => {
    mine := Arc.clone(&hits);
    spawn(&pool, { mine }(io : Io) => {
      mine.*.fetch_add(i32(1), MemoryOrder.Relaxed);
    });
  });
  pool.join_all();
  println(`${hits.*.load(MemoryOrder.Acquire)}`); // 1000
});
export(main);
```

- Every atomic has `load`, `store`, `swap` and `compare_exchange`.
- The integer ones also have `fetch_add`, `fetch_sub`, `fetch_and`, `fetch_or`, `fetch_xor`, `fetch_min`
  and `fetch_max`. Each returns the value from **before** the change, and wraps on overflow.
- `compare_exchange(&mut expected, new, success, failure)` writes `new` if the atomic holds `expected`. If
  not, it returns `false` and puts the value it found into `expected`.

Each call names its `MemoryOrder`; there is no default. Two patterns cover most programs:

- **A counter** that is read after the threads are joined: `Relaxed`.
- **A flag that says that other data is ready**: the writer stores it with `Release`, and the reader loads it
  with `Acquire`. Whoever sees the flag also sees what was written before it.

`AcqRel` is both, for an operation that reads and writes, and `SeqCst` adds one order for all
threads. An order that an operation cannot have, such as `Release` on a `load`, panics. `fence(order)`
orders all accesses of the calling thread.

## Module-Level Bindings

A binding at the top of a module is one value that all threads share:

```yo
{ println } :: import("std/fmt");
{ Thread } :: import("std/thread");
{ AtomicI32, MemoryOrder } :: import("std/sync/atomic");

LIMIT :: i32(5); // a constant: fine on every thread
hits := AtomicI32.new(i32(0)); // `Sync`: fine on every thread
(thread_local(mut(calls)) : i32) = i32(0); // each thread has its own

count :: (fn(io : Io) -> unit)({
  calls = (calls + i32(1));
  hits.fetch_add(calls, MemoryOrder.Relaxed);
});

main :: (fn() -> unit)({
  t := Thread(unit).spawn(count);
  t.join();
  mine := calls;
  println(`${hits.load(MemoryOrder.Relaxed)} ${mine} ${LIMIT}`); // 1 0 5
});
export(main);
```

Code that runs on another thread may not reach

- a binding whose type is not `Sync`, such as an `Rc` or a `RefCell`;
- a `mut(...)` binding that the program writes anywhere.

"Reach" includes every function that the code calls, and the `drop` of every value that ends there. Both are
E0602:

```yo expect=E0602
{ Thread } :: import("std/thread");

(mut(counter) : i32) = i32(0);
bump :: (fn() -> unit)({
  counter = (counter + i32(1)); // fine while only one thread uses it
});

main :: (fn() -> unit)({
  bump();
  t := Thread(i32).spawn((io : Io) => counter);
  _n := t.join();
});
export(main);
```

A `thread_local` holds a value that needs no drop: a number, or a struct of such values.

## Functions and Closures

A closure is `Send` when everything that it captures is, and when its code reaches only bindings that
another thread may reach. The compiler checks this where the closure or the function is handed over: in
`Thread(T).spawn(f)`, in `spawn(&pool, f)`, and for every parameter of a type `Impl(Fn(...), Send)`. A closure that borrows
(`{ &x }`) is never `Send` (E0909): the thread could outlive `x`.

A bare function type says nothing about the code behind it, so a value of the type `fn(...)` in a struct
field, a list or a channel is **not** `Send`. A parameter makes the promise with the type
`Impl(Fn(...), Send)`, and a field with a `Box(Dyn(Fn(...), Send))`. The function is then checked where it is
passed or boxed:

```yo
{ println } :: import("std/fmt");
{ Thread } :: import("std/thread");

greet :: (fn(io : Io) -> unit)({
  println("hello");
});
twice :: (fn(job : Impl(Fn(io : Io) -> unit, Send)) -> unit)({
  t := Thread(unit).spawn({ job }(io : Io) => {
    job(io);
    job(io);
  });
  t.join();
});
Job :: struct(run : Box(Dyn(Fn(io : Io) -> unit, Send)));

main :: (fn() -> unit)({
  twice(greet);
  j := Job(run : dyn(Box.new((io : Io) => greet(io))));
  t := Thread(unit).spawn({ j }(io : Io) => {
    (j.run.*)(io);
  });
  t.join();
});
export(main);
```

Every trait object works like this. `dyn(...)` to a `Dyn(Trait, Send)` checks the concrete type and the code
of its methods, and the object may then cross.

## What Is Not Checked

- **Deadlocks**, as in Rust.
- **Code inside `unsafe(...)` and C code.** There is no atomic pointer type: what it points to could be used only in
  `unsafe(...)`.
- **The bodies of `std` itself**, which use `unsafe(...)` to build the locks. `yo unsafe-report` lists where.

ThreadSanitizer finds the races that a run really meets: `YO_TEST_SANITIZE=thread yo test` (on Linux and
macOS).
