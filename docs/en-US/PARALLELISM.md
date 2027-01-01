# Parallelism

This page is about running code on several CPU cores at once: a `Thread`, a
`ThreadPool`, and the `Channel` that carries values between threads. All of them
are in `std/thread` and `std/sync`.

Work that mostly waits (sockets, files, timers) needs no second thread: one
thread runs thousands of waiting tasks ([ASYNC_AWAIT.md](./ASYNC_AWAIT.md)). Use threads
for work that computes, and for calls that block. What the compiler checks when a value
crosses from one thread to another is in [THREAD_SAFETY.md](./THREAD_SAFETY.md).

## `Thread`

`Thread(T).spawn(body)` starts an OS thread, and `join()` waits for it and returns what
the body returned:

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
{ Thread } :: import("std/thread");

sum :: (fn(xs : ArrayList(i64)) -> i64)({
  (mut(s) : i64) = i64(0);
  for(xs.iter(), x => {
    s = (s + x.*);
  });
  s
});

main :: (fn() -> unit)({
  left := ArrayList(i64).from([i64(1), i64(2), i64(3)]);
  right := ArrayList(i64).from([i64(4), i64(5), i64(6)]);
  t := Thread(i64).spawn({ left }(io : Io) => sum(left)); // `left` moves into the thread
  r := sum(right); // at the same time, on this thread
  println(`${t.join() + r}`); // 21
});
export(main);
```

`Thread(unit)` is a thread that returns nothing.

- The body receives the `Io` of the new thread's own event loop, so it can use
  `io.async` and `io.await`. The tasks it starts stay on that thread. The thread ends
  when the last of them has finished, and `join` waits for that.
- The body owns what it captures. Name a value that is not `Copy` in the capture list
  (`{ left }`) to move it in. Everything that crosses, the result included, has to be
  `Send` ([below](#what-may-cross)).
- A `Thread` is a move-only value, so a thread has one handle. `join()` blocks the
  calling thread. A second `join()` panics, and `is_joined()` tells.
- A handle that is dropped without a `join` detaches its thread: the thread runs on,
  but the program does not wait for it when `main` returns.
- A panic in any thread ends the whole process, so `join` never reports one
  ([ERROR_HANDLING.md](./ERROR_HANDLING.md#a-panic-ends-the-process)).
- A `Thread` has a stack of 2 MiB (1 MiB on Windows), and so has a worker of a
  `ThreadPool`. On Linux and macOS `main` runs on the process's main thread, whose stack
  is usually 8 MiB ([how deep a call can go](./FUNCTIONS.md#how-deep-a-call-can-go)).

`available_parallelism()` is the number of hardware threads, `thread_id()` the OS's
number for the calling thread, and `cpu_id()` the core it runs on right now (`-1` where
the system does not say, as on macOS).

To wait for a thread from a task, without blocking the other tasks, use
`io.await(spawn_blocking(f, io))` ([Blocking work](./ASYNC_AWAIT.md#blocking-work)).

## `ThreadPool`

Starting a thread costs time and memory. For many short pieces of work, a
`ThreadPool` keeps a fixed number of worker threads and hands the pieces to them:

```yo
{ println } :: import("std/fmt");
{ ThreadPool, spawn } :: import("std/thread");
{ Channel } :: import("std/sync/channel");

is_prime :: (fn(n : i32) -> bool)({
  (mut(d) : i32) = i32(2);
  while((d * d) <= n, d = (d + i32(1)), {
    if((n % d) == i32(0), {
      return(false);
    });
  });
  n > i32(1)
});

main :: (fn() -> unit)({
  pool := ThreadPool.with_hardware_threads();
  found := Channel(i32).new(usize(100)); // room for one answer per task
  for(i32(0) .. i32(100), block => {
    tx := found.clone();
    spawn(&pool, { tx, block }(io : Io) => {
      (mut(n) : i32) = i32(0);
      for((block * i32(1000)) .. ((block + i32(1)) * i32(1000)), k => {
        if(is_prime(k), {
          n = (n + i32(1));
        });
      });
      _ := tx.send(n);
    });
  });
  (mut(total) : i32) = i32(0);
  for(i32(0) .. i32(100), _i => {
    total = (total + found.recv().unwrap());
  });
  println(`${total} primes below 100000`); // 9592 primes below 100000
});
export(main);
```

| Call | What it does |
| --- | --- |
| `ThreadPool.new(n)` | a pool of `n` worker threads, `n > 0` |
| `ThreadPool.with_hardware_threads()` | one worker per hardware thread |
| `spawn(&pool, body)` | hands a task to the pool; the first idle worker takes it |
| `spawn_on(&pool, i, body)` | hands a task to worker `i`, and to no other |
| `worker_id()` | inside a task, the worker that runs it: `.Some(i)`; elsewhere `.None` |
| `pool.worker_count()` | the number of workers |
| `pool.join_all()` | waits until the body of every task given so far has returned; the pool stays open |
| `pool.shutdown()` | refuses new tasks, finishes the given ones and ends the workers |
| `pool.is_shutdown()` | tells whether `shutdown` was called |

- `spawn`, `spawn_on` and `worker_id` are functions of the module, not methods.
- Dropping the pool is a `shutdown`. `spawn` after a `shutdown` panics.
- A task returns nothing. Send its result through a `Channel`, as above, or add it
  to an `Arc(Mutex(T))`.
- A worker runs one task at a time, to its end. It has an event loop of its own, whose
  `Io` the task receives. A started task never moves to another worker.
- `join_all` does not wait for the async tasks that a body spawned and left behind;
  `shutdown` does. A body whose result counts awaits its own tasks.
- `spawn_on` is for state that belongs to one worker, such as a cache: give each
  worker its own part of the data, and find it by `worker_id()`. A worker takes the
  tasks that are pinned to it first.
- Do not call `join_all` in a task of the same pool: it would wait for itself.

A pool is a move-only value. Lend it as `&pool`, or share it as `Arc(ThreadPool)`, for
example to let a task hand more work to its own pool:

```yo
{ println } :: import("std/fmt");
{ ThreadPool, spawn } :: import("std/thread");
{ AtomicI32, MemoryOrder } :: import("std/sync/atomic");

main :: (fn() -> unit)({
  done := Arc.new(AtomicI32.new(i32(0)));
  pool := Arc.new(ThreadPool.new(usize(4)));
  spawn(&pool.*, { pool : Arc.clone(&pool), done : Arc.clone(&done) }(io : Io) => {
    for(i32(0) .. i32(3), _i => {
      spawn(&pool.*, { done : Arc.clone(&done) }(io : Io) => {
        done.*.fetch_add(i32(1), MemoryOrder.Relaxed);
      });
    });
  });
  pool.*.join_all(); // the task and the three it submitted
  println(`${done.*.load(MemoryOrder.Relaxed)}`); // 3
});
export(main);
```

When the last owner of such a pool is one of its own tasks, the drop does not wait:
the workers finish the work that was given and then end. A pool in a module-level
binding is never dropped, and the program does not wait for its tasks at the end.

## Channel - Inter-Thread Communication

`std/sync/channel`'s `Channel(T)` is a queue with a fixed capacity. `send` blocks the
thread while the queue is full, and `recv` while it is empty. Any number of threads may
send, and any number may receive.

```yo
{ println } :: import("std/fmt");
{ Channel } :: import("std/sync/channel");
{ Thread } :: import("std/thread");

main :: (fn() -> unit)({
  ch := Channel(i32).new(usize(10));
  tx := ch.clone(); // a second handle on the same queue
  producer := Thread(unit).spawn({ tx }(io : Io) => {
    for(i32(1) ..= i32(3), i => {
      _ := tx.send(i);
    });
    tx.close();
  });
  while(true, {
    match(
      ch.recv(),
      .Ok(v) => println(`got ${v}`), // got 1, got 2, got 3
      .Err(_) => break // closed, and nothing left in the queue
    );
  });
  producer.join();
});
export(main);
```

| Method | What it does |
| --- | --- |
| `Channel(T).new(capacity)` | a new queue |
| `ch.clone()` | another handle on the same queue; the last one frees it |
| `ch.send(v)` | `.Ok(())`, or `.Err(v)` with the value back when the channel is closed |
| `ch.recv()` | `.Ok(v)`, or `.Err(RecvError())` when it is closed and empty |
| `ch.try_send(v)`, `ch.try_recv()` | the same without blocking; `try_recv` gives `.Err(.Empty)` or `.Err(.Disconnected)` |
| `ch.close()` | no more values; those in the queue can still be received |
| `ch.len()`, `ch.is_empty()`, `ch.is_closed()` | look at the queue |

Each thread gets a handle of its own by `clone()`. Using a handle that was moved into a
thread is E0901. `T` has to be `Send`, and the channel needs no `Arc` around it.

`recv` blocks the whole thread and every async task on it. Between tasks of one thread,
use `std/async/channel` ([ASYNC_AWAIT.md](./ASYNC_AWAIT.md#channels-and-locks-between-tasks)).

### A channel that closes by itself

With several producers, it is hard to say who calls `close()`. `Channel(T).receiver(n)`
returns the one `Receiver` of a new queue, and `rx.sender()` and `tx.clone()` make
`Sender`s, which the queue counts. Dropping the last one closes the channel:

```yo
{ println } :: import("std/fmt");
{ Channel } :: import("std/sync/channel");
{ Thread } :: import("std/thread");

main :: (fn() -> unit)({
  rx := Channel(i32).receiver(usize(16));
  for(i32(1) ..= i32(3), i => {
    tx := rx.sender();
    _t := Thread(unit).spawn({ tx, i }(io : Io) => {
      _ := tx.send(i * i);
    }); // the thread drops its `tx` at its end
  });
  (mut(sum) : i32) = i32(0);
  while(true, {
    match(
      rx.recv(),
      .Ok(v) => {
        sum = (sum + v);
      },
      .Err(_) => break // every sender is gone
    );
  });
  println(`${sum}`); // 14
});
export(main);
```

When the `Receiver` is dropped, every later `send` returns `.Err` with its value. There
is one `Receiver` for a queue, and it has no `clone`. `Channel(T).pair(n)` returns
`(tx, rx)`.

## What May Cross

The closure of a thread or a pool task, and the values that go through a channel, have to
be `Send`. The compiler checks it (E0602):

- **`Send`**: numbers, `bool`, `String`; structs, enums, tuples and arrays of `Send` fields;
  the collections of `std/collections` when their elements are `Send`; `Arc(T)` when `T` is
  `Send` and `Sync`; the types of `std/sync`.
- **Not `Send`**: `Rc(T)`, whose count is not atomic, and everything that holds one;
  references; raw pointers; `Io` and `JoinHandle`; a `Dyn(Trait)` without `Send` in its
  bounds.

```yo expect=E0602
{ Thread } :: import("std/thread");

main :: (fn() -> unit)({
  node := Rc.new(i32(42));
  t := Thread(i32).spawn({ node }(io : Io) => node.*); // an `Rc` stays on its thread
  _n := t.join();
});
export(main);
```

To let several threads read the same data, put it into an `Arc`; to let them change it,
into an `Arc(Mutex(T))` or an atomic. The full rules are in
[THREAD_SAFETY.md](./THREAD_SAFETY.md).

## WebAssembly

Under `wasm32-unknown-emscripten`, a thread is a Web Worker that shares the memory of the
program. A browser allows that only on a page that is cross-origin isolated.
`wasm32-wasip1` has no threads: `Thread(T).spawn` and `spawn` of a pool run the closure at
once, on the calling thread ([WASM.md](./WASM.md)).
