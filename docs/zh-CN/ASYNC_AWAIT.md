# Async/Await

本页讲的是在一个线程上同时做几件事：等待许多下载，服务许多连接，在做别的事时让定时器走着。你用
`io.async`、`io.await` 和 `io.spawn` 把工作写成**任务**，当某个任务必须等待时，事件循环就切换到另一个。

任务轮流运行，绝不会在同一时刻运行。要用上多个 CPU 核心的计算，应交给线程
（[PARALLELISM.md](./PARALLELISM.md)）。

## 第一个程序

```yo
{ println } :: import("std/fmt");
{ sleep } :: import("std/time/sleep");
{ Duration } :: import("std/time/duration");

// 等待 `ms` 毫秒，然后给出 `n`。
later :: (fn(n : i32, ms : i64, io : Io) -> Impl(Future(i32)))(
  io.async((io : Io) => {
    io.await(sleep(Duration.from_millis(ms), io));
    println(`${n} is done`);
    n
  })
);

main :: (fn(io : Io) -> unit)({
  // 一个接一个：先 50 ms，再 30 ms。
  x := io.await(later(i32(1), i64(50), io));
  y := io.await(later(i32(2), i64(30), io));

  // 同时进行：两个一共 50 ms。
  a := io.spawn(later(i32(3), i64(50), io));
  b := io.spawn(later(i32(4), i64(30), io));
  ra := a.await(); // Option(i32): .Some(3)
  rb := b.await();
  println(`${x + y + ra.unwrap() + rb.unwrap()}`);
});
export(main);
```

它输出 `1 is done`、`2 is done`、`4 is done`、`3 is done` 和 `10`。

- `io : Io` 是事件循环。`main` 会收到它，所有需要等待的操作都以它为参数。
- `io.async(body)` 产生一个 **future**：保存着这项工作的值。此时什么都还没有运行。
- `io.await(f)` 运行一个 future 并给出它的结果。在此期间，其他任务继续运行。
- `io.spawn(f)` 把一个 future 作为独立的任务启动并立即返回，返回的 `JoinHandle` 用来稍后取结果。

## 任务

### 启动与等待

| 调用 | 作用 |
| --- | --- |
| `io.async((io : Io) => body)` | 产生一个 future；函数体尚未运行 |
| `io.await(f)` | 把 future `f` 运行到结束，返回它的结果 |
| `io.spawn(f)` | 把 `f` 作为任务启动，返回 `JoinHandle(T)` |
| `handle.await()` | 用于 `main` 和普通函数：等待，返回 `Option(T)` |
| `io.await(handle.join(io))` | 在任务内部做同样的事（`std/async`） |
| `handle.abort()` | 取消该任务（[见下文](#取消任务)） |
| `handle.state()`、`handle.is_finished()` | 查看任务，不等待 |
| `yield_now(io)` | 一个 future（`std/async/waker`），让其他任务运行一轮 |

任务被中止时，句柄的结果是 `.None`；否则是 `.Some(value)`。

`io.spawn(f)` 会立即运行任务，直到它第一次等待，然后才返回。此后，只有当别的任务在等待时，一个任务才会运行：
两个 await 之间不会有任何东西打断它。因此一段长计算会拖住该线程的所有其他任务；请把它交给线程
（[阻塞的工作](#阻塞的工作)），或在它的循环里加上 `io.await(yield_now(io))`。

从未被 await 或 spawn 的 future 永远不会运行。把它单独写成一条语句（`later(i32(1), i64(5), io);`）是
E0617。`io.spawn(f);` 则没有问题：句柄被丢弃后，任务继续运行。

`main` 返回时程序结束。仍在等待的任务会被取消，它们的局部变量被丢弃，任务体不再继续。必须完成的工作，请等待它的句柄。
（`Thread` 不同：它会先做完自己启动的任务。）

### 任务捕获什么

`io.async` 的函数体是一个闭包：它复制自己用到的 `Copy` 值，其他值由捕获列表移动或克隆进来
（[CLOSURES.md](./CLOSURES.md)）。

因为所有任务都在一个线程上运行，它们可以通过 `Rc(RefCell(T))` 共享数据，不需要锁：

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
      io.await(yield_now(io)); // 另一个任务在这里运行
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

`with_mut` 的函数体是普通闭包，任务不会在其中挂起，所以别的任务绝不会看到改到一半的数据。如果一段代码中途需要 await，请用
[异步 `Mutex`](#跨越-await-的锁)。

### 错误

可能失败的任务返回 `Result`，它的 future 类型是 `Impl(Future(Result(T, E)))`。`try` 在任务体中与在普通函数中一样，
离开的是这个任务体：

```yo
{ String } :: import("std/string");
{ AnyError } :: import("std/error");
{ fetch } :: import("std/http");

// `url` 处的字节数。
size_of_page :: (fn(url : String, io : Io) -> Impl(Future(Result(usize, AnyError))))(
  io.async({ url }(io : Io) => {
    resp := try(io.await(fetch(url.as_str(), io)));
    .Ok(resp.body.len())
  })
);
```

panic 不是这种错误：无论发生在哪个任务里，它都会结束整个进程
（[ERROR_HANDLING.md](./ERROR_HANDLING.md#panic-会结束整个进程)）。

### `await` 可以写在哪里

凡是可以写表达式的地方都可以写 `io.await`：条件里、`match` 里、一次调用里写两个。源码中的顺序保持不变，没有走到的分支不会等待。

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

只有写在 `io.async` 函数体里的 `io.await` 才会让任务让出线程去等。在普通函数里（包括 `main`），它会**阻塞**该函数，直到结果出来。
事件循环仍会运行其他任务，但是在这次被阻塞的调用内部运行的。所以：

- 需要等待的函数返回 future：`-> Impl(Future(T))`，函数体放在 `io.async` 里；
- 在任务内部，用 `io.await(h.join(io))` 等待句柄，不要用 `h.await()`。

任务内部的阻塞等待可能造成死锁，因为压在它下面的任务要等它返回才能继续。设置环境变量 `YO_ASYNC_STRICT=1`
后，这样的等待是一个 panic：`a blocking await ran inside an async task`。`yo test` 默认使用 AddressSanitizer，
这时会一并设置它。

## 等待多个任务

`std/async` 为每种等待方式各提供一个函数。它们都是 future，在 `main` 和任务中都同样用 `io.await(...)`。

| 函数 | 接受 | 给出 |
| --- | --- | --- |
| `join_all(handles, io)` | `ArrayList(JoinHandle(T))` | 按顺序给出所有结果：`ArrayList(Option(T))` |
| `race(handles, io)` | 同上 | 最先结束的任务的 `(index, handles)`；其他任务继续运行 |
| `race_first(handles, io)` | 同上 | 最先结束的任务的 `Option(T)`；其他任务被中止 |
| `any(handles, io)` | 同上 | 最先完成的任务的 `(Option(index), handles)`；被中止的不算 |
| `any_first(handles, io)` | 同上 | 该任务的 `Option(T)`；其他任务被中止 |
| `select(f, g, io)` | 两个 future | 先完成者：`.Some(.First(a))` 或 `.Some(.Second(b))`；另一个被中止 |
| `timeout(f, limit, io)` | 一个 future 和一个 `Duration` | `.Ok(value)`，或 `.Err(TimeoutError.Elapsed)`，此时 `f` 被中止 |

`race`、`race_first`、`any` 和 `any_first` 遇到空列表会 panic。两个 future 都被中止时 `select` 是 `.None`；`f` 自己被中止时，
`timeout` 是 `.Err(TimeoutError.Aborted)`。

### 同时下载几个页面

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
  // 花费的是最慢那一页的时间，而不是三页之和。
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

页面较多时，要限制同时运行的数量（[见下文](#通道与固定数量的-worker)）。`fetch_with`
接受选项（方法、请求头、请求体、时限），`HttpClient` 则在多次请求之间保持连接。

### 时限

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

重复进行的工作用 `std/time/sleep` 的 `interval(period, io)`：每次 `io.await(t.tick(io))` 等到固定节奏的下一个时刻，
与中间的工作花了多久无关。

把工作本身交给 `timeout`。已经启动的任务也可以限时等待：`timeout(h.join(io), d, io)`，但时限到了只是不再等待，任务会继续运行。

### 按完成的顺序

`race` 会把句柄列表交还，所以可以用循环按完成的先后取结果：把已完成的句柄从列表中取出，再对剩下的句柄调用 `race`。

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

## 服务器

服务器就是一个循环：接受连接，并为每个连接启动一个任务。某个客户端沉默时，它的任务在等待，其他任务照常进行：

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
{ TcpListener, TcpStream, SocketAddr } :: import("std/net");
{ IoError } :: import("std/sys/errors");
{ BufReader } :: import("std/io/bufio");

// 把每一行原样发回，直到客户端关闭。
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
      io.spawn(echo(conn, io)); // 每个连接一个任务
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

任务拥有自己的连接（`{ conn }` 把它移入），无论任务如何结束，套接字都会关闭。`SocketAddr.any(port)`
监听所有网络接口，`SocketAddr.loopback(port)` 只监听本机。`std/net` 中还有 `UdpSocket`，以及用于文件形式套接字的
`UnixListener` 和 `UnixStream`。

`std/http` 有一个小型 HTTP 服务器。它一次处理一个连接，每个连接处理一个请求，适合本地工具或测试：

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

`serve` 会消耗掉服务器。要从另一个任务调用 `stop()`，请先留一份 `server.clone()`。

## 任务之间的通道和锁

### 通道，与固定数量的 worker

`std/async/channel` 的 `Channel(T)` 把值从一个任务带到另一个任务。它最多容纳创建时指定数量的值：满了之后
`send` 等待，空了之后 `recv` 等待。可以有多个任务发送、多个任务接收，所以一个通道加上几个 worker
任务，就能限制同时运行的数量：

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
{ join_all } :: import("std/async");
{ Channel } :: import("std/async/channel");
{ sleep } :: import("std/time/sleep");
{ Duration } :: import("std/time/duration");

// 不断取任务，直到通道关闭且取空；给出完成的个数。
worker :: (fn(jobs : Channel(i64), io : Io) -> Impl(Future(i32)))(
  io.async({ jobs }(io : Io) => {
    (mut(done) : i32) = i32(0);
    while(true, {
      match(
        io.await(jobs.recv(io)),
        .Some(ms) => {
          io.await(sleep(Duration.from_millis(ms), io)); // 实际工作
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
    _sent := io.await(jobs.send(ms, io)); // 通道已关闭时为 .Err(ms)
  });
  jobs.close(); // worker 做完队列中的工作后停止
  (mut(total) : i32) = i32(0);
  for(io.await(join_all(workers, io)), r => {
    total = (total + r.unwrap_or(i32(0)));
  });
  println(`${total} jobs by 3 workers`); // 20 jobs by 3 workers
});
export(main);
```

`try_send` 和 `try_recv` 不等待；`len()` 和 `is_closed()` 用来查看。

另一种形式是 `Channel(T).receiver(capacity)`：它返回唯一的 `Receiver`，而 `rx.sender()` 产生一个 `Sender`。
最后一个 `Sender` 被丢弃时，通道自动关闭；`Receiver` 的 `recv` 返回 `Result`，`.Err` 表示不会再有值了。
`Channel(T).pair(capacity)` 一次返回两端。

这个通道只在一个线程内使用。线程之间请用 `std/sync/channel`
（[PARALLELISM.md](./PARALLELISM.md#channel---线程间通信)）。不要在任务里调用它那个会阻塞的 `recv()`：那会停住整个事件循环，
连发送方也一起停住。

### 跨越 await 的锁

只要没有人在修改途中 await，`Rc(RefCell(T))` 就够了。如果有，`std/async/mutex` 的 `Mutex(T)`
会在这一段结束之前把其他任务挡在外面。用 `Arc(Mutex(T))` 共享它；只在一个线程上时也可以用 `Rc(Mutex(T))`：

```yo
{ println } :: import("std/fmt");
{ Mutex } :: import("std/async/mutex");
{ yield_now } :: import("std/async/waker");

// 读、等待、写：没有锁的话，两次更新会丢掉一次。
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

- `with_lock(body, io)` 在锁内运行一个普通闭包，`with_lock_async(section, io)` 在锁内运行一个 future。无论这一段如何结束
  （提前 `return`、`try` 失败、被中止），两者都会释放锁。
- `with_lock` 的闭包独占该值：在它返回之前，对同一把互斥锁调用 `get`、`set` 或 `unlock` 都会 panic。请通过传给它的 `&mut T` 写入。
- `lock(io)` 和 `unlock()` 是分开的两半，用于没有单一作用域的情形。忘了 `unlock`，锁就一直不释放。
- 锁按到达的先后交给等待的任务。`try_lock()` 不等待。
- 当 `T` 是 `Send` 时，不同线程的事件循环上的任务可以共用一个 `Mutex(T)`。

## 阻塞的工作

阻塞线程的调用（`sleep_blocking`、C 库、长计算）会阻塞该线程的所有任务。`std/thread` 的 `spawn_blocking`
在单独的线程上运行这样的调用，它的 future 等待结果：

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

闭包和它的结果必须是 `Send`（[THREAD_SAFETY.md](./THREAD_SAFETY.md)）。线程在调用时就启动，早于 await。
`wasm32-wasip1` 没有线程，闭包会立即运行，并且确实会阻塞事件循环。

## Stream

`Iterator` 现在就给出值，future 稍后给出一个值。**`Stream`**（`std/async/stream`）则稍后给出值，一个接一个：

```yo ignore
Stream :: trait(
  Item : Type,
  next : (fn(self : &mut Self, io : Io) -> Impl(Future(Option(Self.Item))))
);
```

`.None` 表示流已经结束，而且会一直保持结束。

| 类型 | 它的元素 |
| --- | --- |
| `TcpListener.incoming()`（`std/net/tcp`） | `Result(TcpStream, IoError)`，每个连接一个 |
| `Lines`（`BufReader(...).lines()`，`std/io`） | `Result(String, IoError)` |
| `Watcher`（`std/fs/watch`） | `FsEvent`，直到监视器关闭 |
| `Channel(T)`（`std/async/channel`） | `T`，直到通道关闭且取空 |

可能失败的元素是 `Result`，所以一次失败的 `accept` 不会结束整个流。

`map(f)`、`filter(pred)`、`filter_map(f)`、`take(n)` 和 `skip(n)` 产生一个新的流，并且与 `Iterator`
一样，在被索取之前不从旧流中取任何东西。`for_each(f, io)` 和 `collect(io)`
把流运行到结束。在任务中，能够提前停止的循环要直接写出来，`io.await` 写在任务体里：

```yo
{ println } :: import("std/fmt");
{ Stream } :: import("std/async/stream");

// 一个流的源头：从 `_n` 倒数到 1。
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

`next` 借用这个流（`{ self : &mut self.* }`），所以它的 future 要在产生的地方 await；见
[借用的 future](#借用的-future)。

## 取消任务

`handle.abort()` 取消一个已启动的任务；`timeout`、`select`、`race_first` 和 `any_first`
对它们放弃的任务也这样做。任务停在它所挂起的那个 await 处，局部变量按从新到旧的顺序丢弃，它的句柄给出 `.None`：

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

- 任务正在等待的东西随它一起取消：它 await 的 future 以及更下层的 future、定时器、读操作、在 `Mutex` 或 `Channel`
  队列中的位置。它只是通过句柄等待的任务则继续运行。
- await 之后的代码不会再运行，所以清理工作要放在 `Drop` 里，而不是任务体末尾。
- 被中止的 `recv` 本来会取走的数据，留给下一个 `recv`。
- 系统无法立即收回的操作（Linux 上的读操作、任何文件操作）会先等它结束。在此之前，任务保留它的局部变量和缓冲区，
  等待它的句柄也要等这么久。
- 中止一个已经结束的任务没有任何效果。任务可以通过它拿得到的句柄中止自己：它在下一个需要等待的 await 处结束。

`handle.state()` 是一个 `FutureState`：`Running`、`Completed` 或 `Aborted`。（第四个值 `Cold`
表示尚未启动的 future，句柄不会给出它。）

如果一个等待永远等不到结果，也没有什么会来结束它。在一个没有人发送、又没有关闭的通道上 `recv`，程序会一直运行，占满 CPU 而没有任何提示。

## 作为值的 future

### 只能 await 一次

future 是只能移动的值，await 或 spawn 会消耗它。对同一个 `f` 第二次 `io.await(f)` 是
E0901，对同一个 `JoinHandle` 第二次 `await` 或 `join` 也是。多个任务都需要同一个结果时，只在一处
await，再通过 `Rc(T)` 或通道共享这个值。

### 一个槽位一个 future，以及 `BoxFuture`

每个 `io.async` 块都有自己的类型，`Impl(Future(T))` 代表其中编译器已知的某一个，与所有 `Impl(Trait)`
一样（[TRAITS.md](./TRAITS.md#impl-作为返回类型)）。所以返回 `Impl(Future(T))`
的函数返回的是一个块的 future。一个位置若可能容纳两个块的 future，就是错误：

| 位置 | 错误 |
| --- | --- |
| `cond` 或 `match` 的两个分支、两个 `return`，或重新赋值的变量 | E0630 |
| 类型为 `Impl(Future(T))` 的结构体字段 | E0631 |
| `Dyn` 方法或函数指针 `fn(...) -> Impl(Future(T))` 的结果 | E0632 |
| 内部含有它的结果类型，`Option(Impl(Future(T)))` | E0644 |
| `Dyn(Future(T))` | E0614 |

这些地方都用 `BoxFuture(T)`：它能容纳结果为 `T` 的任何 future，放在堆上自己的一块内存里。
`BoxFuture.new(f)` 不会启动 `f`；`io.await` 和 `io.spawn` 像接受 future 一样接受它：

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

已经在运行的任务不需要装箱：不同任务的句柄类型相同，都是 `JoinHandle(T)`。

### 递归

future 包含它所 await 的 future，所以 await 自己的 future 就会包含自己。这是 E0936；`yo fix`
会写出修复，即在递归调用外面套上 `BoxFuture`：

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

按函数名调用它。在 `io.async` 的函数体里，`recur` 指的是这个函数体，它唯一的参数是 `io`。要遍历目录树或图，用循环加一个
`ArrayList` 保存待访问的位置更简单，而且总共只需要一个 future。

## 借用的 future

任务体可以借用它使用的东西，而不必拥有。在捕获列表中写出借用：变量写 `{ &x }` 或 `{ &mut x }`，本身已是引用的参数写
`{ c : &mut c.* }`。这样的 future 就是**借用的**，与借用的闭包一样；编译器保证它在被借用的值之前结束：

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
  // c.n = i32(5); // E0911：`f` 借用 `c`，直到它最后一次使用
  io.await(f);
  println(`${c.n}`); // 2
});
export(main);
```

借用的 future 可以这样用：

- **在产生的地方 await**，或者**绑定到名字**，稍后再 await。它借用的东西在 future 最后一次使用之前保持冻结（E0911）；
- **返回它**，前提是它借用的一切都来自该函数的 `&` 或 `&mut` 参数。借用局部变量则是 E0912；
- **交给组合子**：按值接受 future 并返回 future 的泛型函数，例如 `timeout` 和 `select`。结果借用各个操作数所借用的东西。
  只要有一方是 `&mut`，两个操作数就不能借用重叠的位置（E0910）。

不可以存储它、把它传给 `io.spawn`、放进 `BoxFuture`，或让逃逸的闭包捕获它（E0909）：那样它可能比所借用的东西活得更久。
请给任务一份自己的值，或者把它作为[作用域子任务](#作用域子任务)启动。

有三种位置不能借给 future，因为在它等待时，别的任务可能改动它们：

- **索引或裸指针后面的位置**，如 `&mut xs(i)`（E0909）。把值取出来，或者借出整个列表。固定大小的 `Array` 的元素可以借出；
- **可变的全局绑定** `mut(G)` 或 `thread_local`（E0909）。改为在任务体内直接使用这个全局名字；
- **`Rc` 或 `Arc` 的载荷，以 `&mut` 借出**（E0919）。经由句柄的共享借用没有问题：
  `h` 是 `Rc` 时可以借出 `&h.*.items`，`m : Arc(Mutex(T))` 时可以写 `io.await(m.*.lock(io))`。

其他细节：

- 计算各个参数时，借用已经生效，所以 `bump_by(&mut c, take(c), io)` 是 E0910。请先把这样的参数算好。
- 方法在 `self` 之上产生的 future，也持有 `self` 所持有的东西：带引用字段的结构体会让它引用的值保持被借用。
- 通过函数值进行的调用，视为借用了传给它的每个位置。

### 作用域子任务

`io.spawn_scoped(f)` 把 `f` 作为当前任务的子任务启动。子任务不会活得比父任务的那个块更久，所以 `f` 可以借用父任务的局部变量：

```yo
{ println } :: import("std/fmt");
{ yield_now } :: import("std/async/waker");
import("std/async"); // 句柄的 `join`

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

- 它写在 `io.async` 的函数体里（在别处是 E0939）。
- 它的句柄 `ScopedJoinHandle(T)`，在离开绑定它的那个块的每条路径上都要 join，包括提前 `return`、`break` 和
  `try`（E0938）。要放弃这项工作，先调用 `h.abort()` 再 join。
- 句柄不能返回、存储或装箱（E0909）。
- 子任务放在父任务的内存里，所以启动它不分配任何内存。父任务被中止时，子任务也被中止，并等到它停下。

## `Io` 值

`Io` 是一个普通的值：一个指向事件循环的指针，加上一张操作表。`main`、`Thread` 和线程池任务各自得到自己线程的
`Io`；任务体得到的是启动它的那次 `io.await` 或 `io.spawn` 的 `Io`。

所有需要等待的操作都接受 `io`（`File.open`、`TcpListener.accept`、`sleep`）。不接受它的调用不可能在事件循环上等待：
`println`、`Instant.now`、`sleep_blocking`。所以签名就说明了一个函数能做什么。日志、时钟或其他服务也用同样的方式传递，作为参数或捕获
（[CAPABILITIES.md](./CAPABILITIES.md)）。

`Io` 和 `JoinHandle` 不是 `Send`，所以任务留在启动它的线程上。

可以用自己的 `Io` 来测试代码，例如时钟不真正等待的 `Io`：`unsafe(Io.from_raw(ctx, vtable))` 由一张操作表
（prelude 中的 `IoVTable`）造出一个。`unsafe(Io.native())` 是当前线程的事件循环，用于入口处，例如由 C 代码调用的回调。

## 自己唤醒任务

通道和锁都建立在 `std/async/waker` 之上。当任务要等待的东西不属于这些时（例如 C 库的回调），可以直接使用它。
一个 `Park` 是一次等待，一个 `Waker` 结束这次等待：

```yo
{ println } :: import("std/fmt");
{ Park, Waker } :: import("std/async/waker");
{ Thread } :: import("std/thread");

main :: (fn(io : Io) -> unit)({
  p := Park.new(io);
  w := p.waker(); // 在等待之前
  t := Thread(unit).spawn({ w }(_io : Io) => {
    w.wake(); // 可以来自任何任务、任何线程
  });
  io.await(p.wait(io));
  t.join();
  println("awake");
});
export(main);
```

- 在等待之前到来的唤醒会被保留：之后的等待立即返回。
- 第二次唤醒，或唤醒一个任务已经不在的 park，没有任何效果。
- 等待的任务已被取消时，`w.wake()` 之后紧接着的 `w.is_woken()` 是 `false`。等待者列表便可以去唤醒下一个。
- `park(register, io)` 是只有一个 waker 时的简写：它把 `Waker` 交给 `register`，然后等待。

## 工作原理

编译器把每个 `io.async` 函数体变成一个**状态机**：一个结构体，保存捕获的值和跨越 await 的局部变量；再加一个函数，从停下的那个
await 处继续运行。等待中的任务就只是这个结构体，它没有栈。

- **内存。** future 就是它的捕获。`io.spawn` 把状态机放进一块堆内存；被 await 的 future 存放在 await
  它的任务里，它所等待的 I/O 操作也是，所以两者都不分配内存。100,000 个各自在 `sleep` 中等待的任务总共约占 35 MB。`io.spawn(f, alloc : .Some(a))` 从分配器 `a`
  取这块内存（[EXPLICIT_ALLOCATORS.md](./EXPLICIT_ALLOCATORS.md)）。
- **帧大小。** 当某个任务或被 await 的 future 大于 `N` 字节时，`yo compile --max-frame-size N` 会失败，并指出源码行。
- **时间。** await 一个不需要等待的 future 需要 10 到 20 ns，启动并 await 这样一个任务需要 15 到 35 ns。
- **这些数字**于 2027-01-01 用 `--optimize 2` 在 x86_64 Linux（AMD Ryzen AI MAX+ 395）上测得。
- **计数。** 任务从不离开它的线程，所以引用计数和事件循环自己的队列都是普通内存，不用原子操作。
- **顺序。** 就绪的任务按就绪的先后运行，事件循环在两轮之间查看已完成的 I/O。所以一个只会调用 `yield_now`
  的任务不会饿死套接字或定时器。

事件循环用系统自己的接口等待：Linux 上是 io_uring 或 epoll，macOS 上是 kqueue，Windows 上是 I/O
完成端口。它们的差别以及环境变量 `YO_IO_BACKEND` 见 [STD_SYS_MODULE.md](./STD_SYS_MODULE.md#后端)。

在 WebAssembly 中，任务、定时器和通道都能用，但没有套接字和进程（[WASM.md](./WASM.md)）。
