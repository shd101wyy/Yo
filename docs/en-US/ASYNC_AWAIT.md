# Async/Await

This page is about doing several things at once on one thread: waiting for many
downloads, serving many connections, running a timer beside other work. You write
the work as **tasks** with `io.async`, `io.await` and `io.spawn`, and an event loop
switches between them whenever one has to wait.

Tasks take turns; they never run at the same moment. A computation that should use
several CPU cores goes to threads instead ([PARALLELISM.md](./PARALLELISM.md)).

## A First Program

```yo
{ println } :: import("std/fmt");
{ sleep } :: import("std/time/sleep");
{ Duration } :: import("std/time/duration");

// Waits `ms` milliseconds, then answers `n`.
later :: (fn(n : i32, ms : i64, io : Io) -> Impl(Future(i32)))(
  io.async((io : Io) => {
    io.await(sleep(Duration.from_millis(ms), io));
    println(`${n} is done`);
    n
  })
);

main :: (fn(io : Io) -> unit)({
  // One after the other: 50 ms, then 30 ms.
  x := io.await(later(i32(1), i64(50), io));
  y := io.await(later(i32(2), i64(30), io));

  // At the same time: 50 ms for both.
  a := io.spawn(later(i32(3), i64(50), io));
  b := io.spawn(later(i32(4), i64(30), io));
  ra := a.await(); // Option(i32): .Some(3)
  rb := b.await();
  println(`${x + y + ra.unwrap() + rb.unwrap()}`);
});
export(main);
```

It prints `1 is done`, `2 is done`, `4 is done`, `3 is done` and `10`.

- `io : Io` is the event loop. `main` receives it, and everything that waits takes
  it as an argument.
- `io.async(body)` makes a **future**: a value that holds the work. Nothing runs
  yet.
- `io.await(f)` runs a future and gives its result. Meanwhile, other tasks run.
- `io.spawn(f)` starts a future as a task of its own and returns at once, with a
  `JoinHandle` to collect the result later.

## Tasks

### Starting and waiting

| Call | What it does |
| --- | --- |
| `io.async((io : Io) => body)` | makes a future; the body does not run yet |
| `io.await(f)` | runs the future `f` to its end and returns its result |
| `io.spawn(f)` | starts `f` as a task and returns a `JoinHandle(T)` |
| `handle.await()` | for `main` and plain functions: waits, and returns `Option(T)` |
| `io.await(handle.join(io))` | the same inside a task (`std/async`) |
| `handle.abort()` | cancels the task ([below](#cancelling-a-task)) |
| `handle.state()`, `handle.is_finished()` | look at the task without waiting |
| `yield_now(io)` | a future (`std/async/waker`) that gives the other tasks one turn |

The result of a handle is `.None` when the task was aborted, and `.Some(value)`
otherwise.

`io.spawn(f)` runs the task at once, up to its first wait, and then returns.
After that, a task runs only while another one waits: between two awaits nothing
interrupts it. A long computation therefore holds up every other task of the thread;
give it to a thread ([Blocking work](#blocking-work)) or put
`io.await(yield_now(io))` into its loop.

A future that is never awaited or spawned never runs. Leaving one as a statement
(`later(i32(1), i64(5), io);`) is E0617. `io.spawn(f);` is fine: a handle that is
dropped leaves its task running.

When `main` returns, the program ends. Tasks that are still waiting are
cancelled, their local variables are dropped, and no body runs on. Await the handles
of the work that has to finish. (A `Thread` is different: it first finishes the tasks
it started.)

### What a task captures

The body of `io.async` is a closure: it copies the `Copy` values it names, and a
capture list moves or clones the others ([CLOSURES.md](./CLOSURES.md)).

Because one thread runs all tasks, they may share data through an
`Rc(RefCell(T))`, without a lock:

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
{ yield_now } :: import("std/async/waker");
{ RefCell } :: import("std/sync/refcell");

main :: (fn(io : Io) -> unit)({
  log := Rc.new(RefCell(String).new(String.new()));
  a := io.spawn(
    io.async({ log : Rc.clone(&log) }(io : Io) => {
      log.*.with_mut(s => s.push_str("a1 "));
      io.await(yield_now(io)); // the other task runs here
      log.*.with_mut(s => s.push_str("a2 "));
    })
  );
  b := io.spawn(
    io.async({ log : Rc.clone(&log) }(io : Io) => {
      log.*.with_mut(s => s.push_str("b1 "));
      io.await(yield_now(io));
      log.*.with_mut(s => s.push_str("b2 "));
    })
  );
  a.await();
  b.await();
  log.*.with(s => println(s)); // a1 b1 a2 b2
});
export(main);
```

A `with_mut` body is a plain closure, in which a task is never suspended, so no other
task sees the data in the middle of a change. For a section that does await, use the
[async `Mutex`](#a-lock-across-awaits).

### Errors

A task that can fail returns a `Result`, and its future is
`Impl(Future(Result(T, E)))`. `try` works in the body as in any function, and
leaves the body:

```yo
{ String } :: import("std/string");
{ AnyError } :: import("std/error");
{ fetch } :: import("std/http");

// The number of bytes at `url`.
size_of_page :: (fn(url : String, io : Io) -> Impl(Future(Result(usize, AnyError))))(
  io.async({ url }(io : Io) => {
    resp := try(io.await(fetch(url.as_str(), io)));
    .Ok(resp.body.len())
  })
);
```

A panic is not such an error: it ends the whole process, whichever task it happens
in ([ERROR_HANDLING.md](./ERROR_HANDLING.md#a-panic-ends-the-process)).

### Where `await` may stand

`io.await` may stand anywhere an expression may: in a condition, in a `match`, twice
in one call. The source order is kept, and a branch that is not taken does not
wait.

```yo
{ println } :: import("std/fmt");
{ yield_now } :: import("std/async/waker");

num :: (fn(n : i32, io : Io) -> Impl(Future(i32)))(
  io.async((io : Io) => {
    io.await(yield_now(io));
    n
  })
);

work :: (fn(io : Io) -> Impl(Future(i32)))(
  io.async((io : Io) => {
    mut(total) := (io.await(num(i32(1), io)) + io.await(num(i32(2), io)));
    while(total < io.await(num(i32(10), io)), {
      total = (total + match(io.await(num(total, io)), 3 => i32(4), _ => i32(1)));
    });
    total
  })
);

main :: (fn(io : Io) -> unit)({
  println(`${io.await(work(io))}`); // 10
});
export(main);
```

Only an `io.await` written in the body of an `io.async` lets the task wait
aside. In a plain function, `main` included, it **blocks** that function until the
result is there. The loop still runs the other tasks, but it runs them inside
the blocked call. So:

- a function that waits returns a future: `-> Impl(Future(T))`, with its body in
  `io.async`;
- inside a task, wait for a handle with `io.await(h.join(io))`, not with
  `h.await()`.

A blocking wait inside a task can deadlock, because the tasks under it cannot go on
before it returns. With the environment variable `YO_ASYNC_STRICT=1` such a wait
is a panic, `a blocking await ran inside an async task`. `yo test` sets it together
with the address sanitizer, which is its default.

## Waiting for Several Tasks

`std/async` has one function for each way to wait. All of them are futures, so
`io.await(...)` them, in `main` and in a task alike.

| Function | Takes | Gives |
| --- | --- | --- |
| `join_all(handles, io)` | `ArrayList(JoinHandle(T))` | every result, in order: `ArrayList(Option(T))` |
| `race(handles, io)` | the same | `(index, handles)` of the first task that ended; the others run on |
| `race_first(handles, io)` | the same | the first task's `Option(T)`; the others are aborted |
| `any(handles, io)` | the same | `(Option(index), handles)` of the first task that completed; aborted ones do not count |
| `any_first(handles, io)` | the same | the same task's `Option(T)`; the others are aborted |
| `select(f, g, io)` | two futures | `.Some(.First(a))` or `.Some(.Second(b))`, whichever completed first; the other is aborted |
| `timeout(f, limit, io)` | a future and a `Duration` | `.Ok(value)`, or `.Err(TimeoutError.Elapsed)`, and then `f` is aborted |

`race`, `race_first`, `any` and `any_first` panic on an empty list. `select` is `.None` when
both futures were aborted, and `timeout` is `.Err(TimeoutError.Aborted)` when `f`
was.

### Downloading several pages at once

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
{ ArrayList } :: import("std/collections/array-list");
{ AnyError } :: import("std/error");
{ fetch } :: import("std/http");
{ join_all } :: import("std/async");

size_of_page :: (fn(url : String, io : Io) -> Impl(Future(Result(usize, AnyError))))(
  io.async({ url }(io : Io) => {
    resp := try(io.await(fetch(url.as_str(), io)));
    .Ok(resp.body.len())
  })
);

main :: (fn(io : Io) -> unit)({
  urls := ArrayList(String).from(
    [
      `http://127.0.0.1:8000/a`,
      `http://127.0.0.1:8000/b`,
      `http://127.0.0.1:8000/c`
    ]
  );
  mut(handles) := ArrayList(JoinHandle(Result(usize, AnyError))).new();
  for(urls.iter(), url => {
    handles.push(io.spawn(size_of_page(url.*.clone(), io)));
  });
  // The time of the slowest page, not of all three.
  for(
    io.await(join_all(handles, io)),
    r =>
      match(
        r,
        .Some(.Ok(n)) => println(`${n} bytes`),
        .Some(.Err(e)) => println(`failed: ${e}`),
        .None => println("aborted")
      )
  );
});
export(main);
```

For more than a handful of pages, limit how many run at the same time
([below](#a-channel-and-a-fixed-number-of-workers)). `fetch_with` takes options (a
method, headers, a body, a time limit), and an `HttpClient` keeps its connections
open between requests.

### A time limit

```yo
{ println } :: import("std/fmt");
{ timeout } :: import("std/async");
{ sleep } :: import("std/time/sleep");
{ Duration } :: import("std/time/duration");

slow_answer :: (fn(io : Io) -> Impl(Future(i32)))(
  io.async((io : Io) => {
    io.await(sleep(Duration.from_secs(i64(5)), io));
    i32(42)
  })
);

main :: (fn(io : Io) -> unit)({
  match(
    io.await(timeout(slow_answer(io), Duration.from_millis(i64(20)), io)),
    .Ok(v) => println(`${v}`),
    .Err(e) => println(`${e}`) // timeout: the deadline elapsed before the task finished
  );
});
export(main);
```

`interval(period, io)` of `std/time/sleep` is for work that repeats: each `io.await(t.tick(io))` waits for the
next point of a fixed rhythm, however long the work in between took.

Give `timeout` the work itself. A task that is already spawned can be waited for
with a limit, `timeout(h.join(io), d, io)`, but when the limit passes, only the
waiting ends: the task runs on.

### In the order they finish

`race` gives the list of handles back, so a loop can take the results as they
come: take the finished handle out of the list and race the rest.

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
{ race } :: import("std/async");
{ sleep } :: import("std/time/sleep");
{ Duration } :: import("std/time/duration");

later :: (fn(ms : i64, io : Io) -> Impl(Future(i64)))(
  io.async((io : Io) => {
    io.await(sleep(Duration.from_millis(ms), io));
    ms
  })
);

main :: (fn(io : Io) -> unit)({
  mut(running) := ArrayList(JoinHandle(i64)).new();
  for(ArrayList(i64).from([i64(60), i64(20), i64(40)]), ms => {
    running.push(io.spawn(later(ms, io)));
  });
  while(!running.is_empty(), {
    (first, rest) := io.await(race(running, io));
    running = rest;
    match(
      running.remove(first).await(),
      .Some(ms) => println(`${ms}`), // 20, 40, 60
      .None => ()
    );
  });
});
export(main);
```

## A Server

A server is a loop that accepts connections and spawns one task for each. While a
client is silent, its task waits and the others go on:

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
{ TcpListener, TcpStream, SocketAddr } :: import("std/net");
{ IoError } :: import("std/sys/errors");
{ BufReader } :: import("std/io/bufio");

// Sends every line back, until the client closes.
echo :: (fn(conn : TcpStream, io : Io) -> Impl(Future(Result(unit, IoError))))(
  io.async({ conn }(io : Io) => {
    reader := BufReader(TcpStream).new(conn);
    while(true, {
      mut(line) := String.new();
      n := try(io.await(reader.read_line(&mut line, io)));
      if(n == usize(0), {
        break;
      });
      try(io.await(reader.get_ref().write_all(line.as_bytes(), io)));
    });
    .Ok(())
  })
);

serve :: (fn(listener : TcpListener, io : Io) -> Impl(Future(Result(unit, IoError))))(
  io.async({ listener }(io : Io) => {
    while(true, {
      conn := try(io.await(listener.accept(io)));
      io.spawn(echo(conn, io)); // one task per connection
    });
    .Ok(())
  })
);

main :: (fn(io : Io) -> unit)(
  match(
    io.await(TcpListener.bind(SocketAddr.loopback(u16(8080)), io)),
    .Ok(listener) => {
      println(`listening on ${listener.local_addr()}`);
      match(io.await(serve(listener, io)), .Ok(_) => (), .Err(e) => println(`accept: ${e}`));
    },
    .Err(e) => println(`bind: ${e}`)
  )
);
export(main);
```

The task owns its connection (`{ conn }` moves it in), and the socket is closed when
the task ends, however it ends. `SocketAddr.any(port)` listens on every network
interface, `SocketAddr.loopback(port)` on this machine alone. `std/net` also has `UdpSocket` and, for
sockets that are files, `UnixListener` and `UnixStream`.

For HTTP, `std/http` has a small server. It handles one connection at a time and
one request per connection, which is right for a local tool or a test:

```yo
{ println } :: import("std/fmt");
{ HttpServer, HttpResponse, StatusCode } :: import("std/http");
{ SocketAddr } :: import("std/net");

main :: (fn(io : Io) -> unit)(
  match(
    io.await(HttpServer.bind(SocketAddr.loopback(u16(8080)), io)),
    .Ok(server) => {
      println(`http://${server.local_addr()}`);
      r := io.await(
        server.serve(
          req -> HttpResponse.with_status(StatusCode.OK()).with_body(`hello ${req.path}\n`.as_str()),
          io
        )
      );
      match(r, .Ok(_) => (), .Err(e) => println(`serve: ${e}`));
    },
    .Err(e) => println(`bind: ${e}`)
  )
);
export(main);
```

`serve` consumes the server. Keep a `server.clone()` to call `stop()` from another
task.

## Channels and Locks Between Tasks

### A channel, and a fixed number of workers

`std/async/channel`'s `Channel(T)` carries values from task to task. It holds at
most the number of values it was made with: `send` waits while it is full, and
`recv` while it is empty. Several tasks may send and several may receive, so a
channel with a few worker tasks limits how much runs at the same time:

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
{ join_all } :: import("std/async");
{ Channel } :: import("std/async/channel");
{ sleep } :: import("std/time/sleep");
{ Duration } :: import("std/time/duration");

// Takes jobs until the channel is closed and empty; answers how many it did.
worker :: (fn(jobs : Channel(i64), io : Io) -> Impl(Future(i32)))(
  io.async({ jobs }(io : Io) => {
    (mut(done) : i32) = i32(0);
    while(true, {
      match(
        io.await(jobs.recv(io)),
        .Some(ms) => {
          io.await(sleep(Duration.from_millis(ms), io)); // the work
          done = (done + i32(1));
        },
        .None => break
      );
    });
    done
  })
);

main :: (fn(io : Io) -> unit)({
  jobs := Channel(i64).new(usize(8));
  mut(workers) := ArrayList(JoinHandle(i32)).new();
  for(i32(0) .. i32(3), _i => {
    workers.push(io.spawn(worker(jobs.clone(), io)));
  });
  for(i64(1) ..= i64(20), ms => {
    _sent := io.await(jobs.send(ms, io)); // .Err(ms) if the channel is closed
  });
  jobs.close(); // the workers finish what is queued, then stop
  (mut(total) : i32) = i32(0);
  for(io.await(join_all(workers, io)), r => {
    total = (total + r.unwrap_or(i32(0)));
  });
  println(`${total} jobs by 3 workers`); // 20 jobs by 3 workers
});
export(main);
```

`try_send` and `try_recv` do not wait, and `len()` and `is_closed()` look.

`Channel(T).receiver(capacity)` is the other form: it returns the one `Receiver`,
and `rx.sender()` makes a `Sender`. The channel closes by itself when the last
`Sender` is dropped, and `recv` on a `Receiver` is a `Result`, whose `.Err` says that
no value will come any more. `Channel(T).pair(capacity)` returns both ends.

This channel stays on one thread. Between threads, use `std/sync/channel`
([PARALLELISM.md](./PARALLELISM.md#channel---inter-thread-communication)). Do not
call its blocking `recv()` in a task: that stops the whole loop, the sender
included.

### A lock across awaits

An `Rc(RefCell(T))` is enough while nobody awaits in the middle of a change. For a
section that does, `std/async/mutex`'s `Mutex(T)` keeps the other tasks out until
the section ends. Share it as `Arc(Mutex(T))`, or as `Rc(Mutex(T))` on one thread:

```yo
{ println } :: import("std/fmt");
{ Mutex } :: import("std/async/mutex");
{ yield_now } :: import("std/async/waker");

// Reads, waits and writes: without the lock, one of two updates would be lost.
add_slowly :: (fn(m : Arc(Mutex(i64)), n : i64, io : Io) -> Impl(Future(unit)))(
  io.async({ m, n }(io : Io) =>
    io.await(
      m.*.with_lock_async(
        io.async({ m : Arc.clone(&m), n }(io : Io) => {
          before := m.*.get();
          io.await(yield_now(io));
          m.*.set(before + n);
        }),
        io
      )
    ))
);

main :: (fn(io : Io) -> unit)({
  m := Arc.new(Mutex(i64).new(i64(0)));
  a := io.spawn(add_slowly(Arc.clone(&m), i64(1), io));
  b := io.spawn(add_slowly(Arc.clone(&m), i64(10), io));
  a.await();
  b.await();
  n := io.await(m.*.with_lock(v => v.*, io));
  println(`${n}`); // 11
});
export(main);
```

- `with_lock(body, io)` runs a plain closure under the lock, and
  `with_lock_async(section, io)` a future. Both release the lock however the
  section ends: an early `return`, a failed `try`, an abort.
- The closure of `with_lock` has the value to itself: `get`, `set` and `unlock` on the
  same mutex panic until it returns. Write through the `&mut T` that it is given.
- `lock(io)` and `unlock()` are the two halves for a section that no single scope
  holds. Nothing releases the lock if you forget `unlock`.
- The lock goes to the waiting tasks in the order they came. `try_lock()` does not
  wait.
- Tasks on the loops of different threads may share one `Mutex(T)` when `T` is
  `Send`.

## Blocking Work

A call that blocks the thread (`sleep_blocking`, a C library, a long computation)
blocks all its tasks. `spawn_blocking` of `std/thread` runs such a call on a thread of
its own, and its future waits for the value:

```yo
{ println } :: import("std/fmt");
{ spawn_blocking } :: import("std/thread");

sum_to :: (fn(n : i64) -> i64)({
  (mut(s) : i64) = i64(0);
  for(i64(1) ..= n, i => {
    s = (s + i);
  });
  s
});

main :: (fn(io : Io) -> unit)({
  n := io.await(spawn_blocking(() => sum_to(i64(1000000)), io));
  println(`${n}`); // 500000500000
});
export(main);
```

The closure and its result have to be `Send`
([THREAD_SAFETY.md](./THREAD_SAFETY.md)). The thread starts at the call, before the
await. Under `wasm32-wasip1`, which has no threads, the closure runs at once and does
block the loop.

## Streams

An `Iterator` yields values now, and a future one value later. A **`Stream`**
(`std/async/stream`) yields values later, one after the other:

```yo ignore
Stream :: trait(
  Item : Type,
  next : (fn(self : &mut Self, io : Io) -> Impl(Future(Option(Self.Item))))
);
```

`.None` means that the stream is finished, and it stays finished.

| Type | Its items |
| --- | --- |
| `TcpListener.incoming()` (`std/net/tcp`) | `Result(TcpStream, IoError)`, one per connection |
| `Lines` (`BufReader(...).lines()`, `std/io`) | `Result(String, IoError)` |
| `Watcher` (`std/fs/watch`) | `FsEvent`, until the watcher is closed |
| `Channel(T)` (`std/async/channel`) | `T`, until the channel is closed and empty |

An item that can fail is a `Result`, so one failed `accept` does not end the
stream.

`map(f)`, `filter(pred)`, `filter_map(f)`, `take(n)` and `skip(n)` make a new
stream and take nothing from the old one before they are asked, as on an `Iterator`.
`for_each(f, io)` and `collect(io)` run a stream to its end. In a task, a loop that
can stop early is written out, with the `io.await` in the body of the task:

```yo
{ println } :: import("std/fmt");
{ Stream } :: import("std/async/stream");

// A stream source: counts down from `_n` to 1.
Countdown :: struct(_n : i32);
impl(
  Countdown,
  Stream(
    Item : i32,
    next : (fn(self : &mut Self, io : Io) -> Impl(Future(Option(i32))))(
      io.async({ self : &mut self.* }(io : Io) =>
        cond(
          (self._n <= i32(0)) => .None,
          true => {
            v := self._n;
            self._n = (self._n - i32(1));
            .Some(v)
          }
        ))
    )
  )
);

print_until :: (fn(generic(S : Type), stream : S, stop : i32, io : Io, where(S <: Stream(Item :: i32))) -> Impl(Future(unit)))(
  io.async({ stream, stop }(io : Io) => {
    mut(s) := stream;
    while(true, {
      match(
        io.await(s.next(io)),
        .Some(x) => {
          if(x == stop, {
            break;
          });
          println(`${x}`);
        },
        .None => break
      );
    });
  })
);

main :: (fn(io : Io) -> unit)({
  evens := Countdown(_n : i32(9)).filter(x => ((x.* % i32(2)) == i32(0)));
  io.await(print_until(evens, i32(4), io)); // 8, 6
  squares := io.await(Countdown(_n : i32(3)).map(x => (x * x)).collect(io));
  println(`${squares}`); // [9, 4, 1]
});
export(main);
```

`next` borrows the stream (`{ self : &mut self.* }`), so its future is awaited where it is
made; see [Borrowing futures](#borrowing-futures).

## Cancelling a Task

`handle.abort()` cancels a spawned task, and `timeout`, `select`, `race_first` and
`any_first` do the same to the tasks they give up. The task stops at the await it is
suspended in, its local variables are dropped, newest first, and its handle gives
`.None`:

```yo
{ println } :: import("std/fmt");
{ sleep } :: import("std/time/sleep");
{ Duration } :: import("std/time/duration");

Lamp :: struct(name : i32);
impl(
  Lamp,
  Drop(
    drop : (fn(self : &mut Self) -> unit)({
      println(`lamp ${self.name} is off`);
    })
  )
);

main :: (fn(io : Io) -> unit)({
  h := io.spawn(
    io.async((io : Io) => {
      _a := Lamp(name : i32(1));
      _b := Lamp(name : i32(2));
      io.await(sleep(Duration.from_secs(i64(60)), io));
      i32(7)
    })
  );
  println(`running: ${h.state() == FutureState.Running}`); // running: true
  h.abort(); // lamp 2 is off, lamp 1 is off
  println(`none: ${h.await().is_none()}`); // none: true
});
export(main);
```

- What the task waits for is cancelled with it: the future it awaits and the
  futures under that one, a timer, a read, a place in the queue of a `Mutex` or a
  `Channel`. A task that it only waits for through a handle runs on.
- Code after the await never runs, so cleanup belongs in a `Drop`, not at the end of
  the body.
- Data an aborted `recv` would have taken stays for the next one.
- An operation that the system cannot take back at once (a read on Linux, any file
  operation) is waited for first. Until it has ended, the task keeps its locals and
  its buffers, and waiting for its handle takes that long.
- Aborting a finished task does nothing. A task may abort itself through a handle
  it can reach: it ends at its next await that has to wait.

`handle.state()` is a `FutureState`: `Running`, `Completed` or `Aborted`. (`Cold`,
the fourth value, is a future that has not started, and a handle never shows it.)

Nothing ends a wait that cannot end. A `recv` on an open channel to which nobody
sends leaves the program running, with a busy CPU and no message.

## Futures as Values

### Awaited once

A future is a move-only value, and awaiting or spawning it consumes it. A
second `io.await(f)` is E0901, and so is a second `await` or `join` of one
`JoinHandle`. When several tasks need one result, await it in one place and share the
value, as an `Rc(T)` or through a channel.

### One future per slot, and `BoxFuture`

Every `io.async` block has a type of its own, and `Impl(Future(T))` stands for one
of them, which the compiler knows, like every `Impl(Trait)`
([TRAITS.md](./TRAITS.md#impl-as-return-type)). So a function that returns
`Impl(Future(T))` returns the future of one block. A place that could hold
the futures of two blocks is an error:

| Place | Error |
| --- | --- |
| two arms of a `cond` or a `match`, two `return`s, or a reassigned variable | E0630 |
| a struct field of type `Impl(Future(T))` | E0631 |
| the result of a `Dyn` method or of a function pointer `fn(...) -> Impl(Future(T))` | E0632 |
| a result that holds one, `Option(Impl(Future(T)))` | E0644 |
| `Dyn(Future(T))` | E0614 |

`BoxFuture(T)` is the type for all these places: it holds any future with the result
`T`, in a block of its own on the heap. `BoxFuture.new(f)` does not start `f`; `io.await` and
`io.spawn` take the box like a future:

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
{ yield_now } :: import("std/async/waker");

one :: (fn(io : Io) -> Impl(Future(i32)))(io.async((io : Io) => i32(1)));
later :: (fn(n : i32, io : Io) -> Impl(Future(i32)))(
  io.async((io : Io) => {
    io.await(yield_now(io));
    n
  })
);

main :: (fn(io : Io) -> unit)({
  jobs := ArrayList(BoxFuture(i32)).from([BoxFuture.new(one(io)), BoxFuture.new(later(i32(41), io))]);
  (mut(sum) : i32) = i32(0);
  for(jobs, job => {
    sum = (sum + io.await(job));
  });
  println(`${sum}`); // 42
});
export(main);
```

Tasks that are already running need no box: handles of different tasks have the
same type, `JoinHandle(T)`.

### Recursion

A future holds the futures it awaits, so one that awaits itself would contain
itself. That is E0936, and `yo fix` writes the repair, a `BoxFuture` around the
recursive call:

```yo
{ println } :: import("std/fmt");

fib :: (fn(n : i32, io : Io) -> Impl(Future(i32)))(
  io.async(
    (io : Io) =>
      cond(
        (n < i32(2)) => n,
        true => (io.await(BoxFuture.new(fib(n - i32(1), io))) + io.await(BoxFuture.new(fib(n - i32(2), io))))
      )
  )
);

main :: (fn(io : Io) -> unit)({
  println(`${io.await(fib(i32(10), io))}`); // 55
});
export(main);
```

Call the function by its name. Inside the `io.async` body, `recur` names that body,
whose one parameter is `io`. To walk a directory tree or a graph, a loop over an
`ArrayList` of the places still to visit is simpler and needs one future in all.

## Borrowing Futures

A body may borrow instead of owning what it uses. Name the borrow in the capture
list: `{ &x }` or `{ &mut x }` for a variable, and `{ c : &mut c.* }` for a parameter
that is a reference already. The future then **borrows**, like a closure that does, and
the compiler makes sure that it ends before the borrowed value does:

```yo
{ println } :: import("std/fmt");

Counter :: struct(n : i32);
bump :: (fn(c : &mut Counter, io : Io) -> Impl(Future(unit)))(
  io.async({ c : &mut c.* }(io : Io) => {
    c.n = (c.n + i32(1));
  })
);

main :: (fn(io : Io) -> unit)({
  mut(c) := Counter(n : i32(0));
  io.await(bump(&mut c, io));
  f := bump(&mut c, io);
  // c.n = i32(5); // E0911: `f` borrows `c` until its last use
  io.await(f);
  println(`${c.n}`); // 2
});
export(main);
```

What you may do with a borrowing future:

- **await it where it is made**, or **bind it** and await it later. What it borrows
  stays frozen until the last use of the future (E0911);
- **return it**, when everything it borrows is a `&` or `&mut` parameter of that
  function. Borrowing a local is E0912;
- **pass it to a combinator**: a generic function that takes a future by value and
  returns a future, such as `timeout` and `select`. The result borrows what the
  operands borrow. Two operands may not borrow overlapping places when one of the
  borrows is `&mut` (E0910).

You may not store it, pass it to `io.spawn`, put it into a `BoxFuture`, or capture it
in a closure that escapes (E0909): then it could outlive what it borrows. Give the
task a value of its own, or start it as a [scoped child](#scoped-children).

Three places cannot be lent to a future, because another task could change them
while this one waits:

- **a place behind an index or a raw pointer**, `&mut xs(i)` (E0909). Take the value
  out, or lend the whole list. An element of a fixed-size `Array` may be lent;
- **a mutable global**, `mut(G)` or a `thread_local` (E0909). Name the global inside
  the body instead;
- **the payload of an `Rc` or an `Arc`, as `&mut`** (E0919). A shared borrow
  through the handle is fine: `&h.*.items` with `h` an `Rc`, or
  `io.await(m.*.lock(io))` with `m : Arc(Mutex(T))`.

Other details:

- The arguments of a call are evaluated while the borrow is held, so
  `bump_by(&mut c, take(c), io)` is E0910. Compute such an argument before.
- A future that a method makes over `self` also holds what `self` holds: a struct
  with a reference field keeps the value behind it borrowed.
- A call through a function value is taken to borrow every place it is given.

### Scoped children

`io.spawn_scoped(f)` starts `f` as a child of the calling task. Because the child
cannot outlive its parent's block, `f` may borrow the parent's locals:

```yo
{ println } :: import("std/fmt");
{ yield_now } :: import("std/async/waker");
import("std/async"); // the handle's `join`

fill :: (fn(buf : &mut i32, n : i32, io : Io) -> Impl(Future(unit)))(
  io.async({ buf : &mut buf.*, n }(io : Io) => {
    io.await(yield_now(io));
    buf.* = n;
  })
);

both :: (fn(io : Io) -> Impl(Future(i32)))(
  io.async((io : Io) => {
    mut(x) := i32(0);
    mut(y) := i32(0);
    a := io.spawn_scoped(fill(&mut x, i32(40), io));
    b := io.spawn_scoped(fill(&mut y, i32(2), io));
    _a := io.await(a.join(io));
    _b := io.await(b.join(io));
    x + y
  })
);

main :: (fn(io : Io) -> unit)({
  println(`${io.await(both(io))}`); // 42
});
export(main);
```

- It is written in an `io.async` body (elsewhere E0939).
- Its handle, a `ScopedJoinHandle(T)`, is joined on every way out of the block that
  binds it, an early `return`, a `break` and a `try` included (E0938). To give the
  work up, call `h.abort()` and then join.
- The handle cannot be returned, stored or boxed (E0909).
- The child lives in its parent's memory, so starting it allocates nothing. When the
  parent is aborted, the child is aborted and waited for.

## The `Io` Value

An `Io` is a plain value: a pointer to an event loop and a table of its
operations. `main`, a `Thread` and a pool task are each handed the `Io` of their own
thread, and a task body receives the `Io` of the `io.await` or `io.spawn` that
started it.

Everything that waits takes an `io` (`File.open`, `TcpListener.accept`, `sleep`).
A call that does not take one cannot wait on the loop: `println`, `Instant.now`,
`sleep_blocking`. So a signature shows what a function can do. A logger, a clock or
another service is passed the same way, as a parameter or a capture
([CAPABILITIES.md](./CAPABILITIES.md)).

An `Io` and a `JoinHandle` are not `Send`, so a task stays on the thread that
started it.

Code can be tested with an `Io` of your own, for example one whose clock does not
wait: `unsafe(Io.from_raw(ctx, vtable))` makes one from a table of operations
(`IoVTable`, in the prelude). `unsafe(Io.native())` is the calling thread's loop.
It is for entry points, such as a callback that C code calls.

## Waking a Task Yourself

Channels and locks are built on `std/async/waker`. Use it directly when a task has
to wait for something that is none of these, such as a callback of a C library. A `Park`
is one wait, and a `Waker` ends it:

```yo
{ println } :: import("std/fmt");
{ Park, Waker } :: import("std/async/waker");
{ Thread } :: import("std/thread");

main :: (fn(io : Io) -> unit)({
  p := Park.new(io);
  w := p.waker(); // before the wait
  t := Thread(unit).spawn({ w }(_io : Io) => {
    w.wake(); // from any task, and from any thread
  });
  io.await(p.wait(io));
  t.join();
  println("awake");
});
export(main);
```

- A wake that comes before the wait is kept: the wait then returns at once.
- A second wake, or the wake of a park whose task is gone, does nothing.
- `w.is_woken()` right after `w.wake()` is `false` when the waiting task was
  cancelled. A list of waiters then wakes the next one.
- `park(register, io)` is the short form for one waker: it hands the `Waker` to
  `register` and then waits.

## How It Works

The compiler turns each `io.async` body into a **state machine**: a struct with the
captured values and the locals that live across an await, and a function that continues
at the await where the body stopped. A waiting task is that struct and nothing else; it
has no stack.

- **Memory.** A future is its captures. `io.spawn` puts the state machine into one
  heap block; a future that is awaited lives inside the task that awaits it, and so
  does the I/O operation it waits for, so neither allocates. 100,000 tasks that
  each wait in a `sleep` take about 35 MB together.
  `io.spawn(f, alloc : .Some(a))` takes the block from the allocator `a`
  ([EXPLICIT_ALLOCATORS.md](./EXPLICIT_ALLOCATORS.md)).
- **Frame size.** `yo compile --max-frame-size N` fails when a task or an awaited
  future is larger than `N` bytes, and names its source line.
- **Time.** Awaiting a future that does not have to wait takes 10 to 20 ns, and
  spawning and awaiting such a task 15 to 35 ns.
- **These figures** were measured on 2027-01-01 with `--optimize 2` on x86_64 Linux
  (AMD Ryzen AI MAX+ 395).
- **Counts.** A task never leaves its thread, so reference counts and the loop's own
  queues are plain memory, without atomic operations.
- **Order.** Ready tasks run in the order they became ready, and the loop looks for
  finished I/O between two rounds. So a task that only calls `yield_now` cannot starve a
  socket or a timer.

The loop waits with the system's own interface: io_uring or epoll on Linux, kqueue
on macOS, I/O completion ports on Windows. How they differ, and the variable
`YO_IO_BACKEND`, is in [STD_SYS_MODULE.md](./STD_SYS_MODULE.md#the-backends).

In WebAssembly, tasks, timers and channels work, and there are no sockets and no
processes ([WASM.md](./WASM.md)).
