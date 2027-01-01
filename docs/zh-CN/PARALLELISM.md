# 并行

本页讲的是让代码同时在多个 CPU 核心上运行：`Thread`、`ThreadPool`，以及在线程之间传值的 `Channel`。它们都在
`std/thread` 和 `std/sync` 中。

大部分时间在等待的工作（套接字、文件、定时器）不需要第二个线程：一个线程就能运行成千上万个等待中的任务
（[ASYNC_AWAIT.md](./ASYNC_AWAIT.md)）。线程用于计算，以及会阻塞的调用。值从一个线程到另一个线程时编译器检查什么，见
[THREAD_SAFETY.md](./THREAD_SAFETY.md)。

## `Thread`

`Thread(T).spawn(body)` 启动一个操作系统线程，`join()` 等待它并返回线程体的返回值：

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
  t := Thread(i64).spawn({ left }(io : Io) => sum(left)); // `left` 移入线程
  r := sum(right); // 同时在当前线程上
  println(`${t.join() + r}`); // 21
});
export(main);
```

`Thread(unit)` 是不返回值的线程。

- 线程体得到新线程自己的事件循环的 `Io`，所以可以使用 `io.async` 和 `io.await`。它启动的任务留在该线程上。最后一个任务结束后，线程才结束，
  `join` 会一直等到那时。
- 线程体拥有它捕获的东西。不是 `Copy` 的值要写进捕获列表（`{ left }`）才能移入。所有跨越线程的东西，包括返回值，都必须是
  `Send`（[见下文](#什么可以跨越线程)）。
- `Thread` 是只能移动的值，所以一个线程只有一个句柄。`join()` 阻塞调用它的线程。第二次 `join()` 会 panic，
  `is_joined()` 可以查询。
- 没有 `join` 就被丢弃的句柄会让线程分离：线程继续运行，但 `main` 返回时程序不会等它。
- 任何线程中的 panic 都会结束整个进程，所以 `join` 从不报告 panic
  （[ERROR_HANDLING.md](./ERROR_HANDLING.md#panic-会结束整个进程)）。
- `Thread` 的栈是 2 MiB（Windows 上是 1 MiB），`ThreadPool` 的工作线程也一样。在 Linux 和 macOS 上，`main` 运行在进程的主线程上，
  它的栈通常是 8 MiB（[调用能有多深](./FUNCTIONS.md#调用能有多深)）。

`available_parallelism()` 是硬件线程数，`thread_id()` 是操作系统给当前线程的编号，`cpu_id()`
是它此刻所在的核心（系统不提供时为 `-1`，例如 macOS）。

要在任务中等待一个线程，又不阻塞其他任务，用 `io.await(spawn_blocking(f, io))`
（[阻塞的工作](./ASYNC_AWAIT.md#阻塞的工作)）。

## `ThreadPool`

启动线程要花时间和内存。对于许多小块的工作，`ThreadPool` 保有固定数量的工作线程，并把工作分给它们：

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
  found := Channel(i32).new(usize(100)); // 每个任务一个结果的空间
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

| 调用 | 作用 |
| --- | --- |
| `ThreadPool.new(n)` | 有 `n` 个工作线程的线程池，`n > 0` |
| `ThreadPool.with_hardware_threads()` | 每个硬件线程一个工作线程 |
| `spawn(&pool, body)` | 把任务交给线程池；第一个空闲的工作线程取走它 |
| `spawn_on(&pool, i, body)` | 把任务交给工作线程 `i`，只由它运行 |
| `worker_id()` | 在任务内：运行它的工作线程，`.Some(i)`；在别处是 `.None` |
| `pool.worker_count()` | 工作线程数 |
| `pool.join_all()` | 等到此前交给线程池的每个任务的函数体都已返回；线程池保持开放 |
| `pool.shutdown()` | 拒绝新任务，做完已有的任务，结束工作线程 |
| `pool.is_shutdown()` | 是否调用过 `shutdown` |

- `spawn`、`spawn_on` 和 `worker_id` 是模块的函数，不是方法。
- 丢弃线程池就是 `shutdown`。`shutdown` 之后再 `spawn` 会 panic。
- 任务不返回值。像上面那样用 `Channel` 送出结果，或者把它加到一个 `Arc(Mutex(T))` 里。
- 工作线程一次只运行一个任务，直到它结束。它有自己的事件循环，任务得到的就是它的 `Io`。已开始的任务绝不会移到另一个工作线程。
- `join_all` 不等待任务体启动后丢下不管的异步任务，`shutdown` 会等。如果任务体的结果有用，就应自己 await 它启动的任务。
- `spawn_on` 用于属于某一个工作线程的状态，例如缓存：给每个工作线程一份自己的数据，用 `worker_id()`
  找到它。工作线程先取固定给自己的任务。
- 不要在线程池自己的任务里调用 `join_all`：它会等待自己。

线程池是只能移动的值。用 `&pool` 借出，或以 `Arc(ThreadPool)` 共享，例如让任务向自己所在的线程池再提交工作：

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
  pool.*.join_all(); // 这个任务以及它提交的三个
  println(`${done.*.load(MemoryOrder.Relaxed)}`); // 3
});
export(main);
```

如果这样的线程池的最后一个所有者是它自己的任务，丢弃时不会等待：工作线程做完已有的工作后结束。放在模块级绑定里的线程池永远不会被丢弃，
程序结束时也不等待它的任务。

## Channel - 线程间通信

`std/sync/channel` 的 `Channel(T)` 是容量固定的队列。队列满时 `send` 阻塞线程，空时 `recv`
阻塞线程。发送的线程和接收的线程都可以有任意多个。

```yo
{ println } :: import("std/fmt");
{ Channel } :: import("std/sync/channel");
{ Thread } :: import("std/thread");

main :: (fn() -> unit)({
  ch := Channel(i32).new(usize(10));
  tx := ch.clone(); // 同一个队列的第二个句柄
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
      .Err(_) => break // 已关闭，且队列已空
    );
  });
  producer.join();
});
export(main);
```

| 方法 | 作用 |
| --- | --- |
| `Channel(T).new(capacity)` | 新的队列 |
| `ch.clone()` | 同一个队列的另一个句柄；最后一个句柄释放队列 |
| `ch.send(v)` | `.Ok(())`；通道已关闭时为 `.Err(v)`，把值交还 |
| `ch.recv()` | `.Ok(v)`；通道已关闭且取空时为 `.Err(RecvError())` |
| `ch.try_send(v)`、`ch.try_recv()` | 同样的操作但不阻塞；`try_recv` 给出 `.Err(.Empty)` 或 `.Err(.Disconnected)` |
| `ch.close()` | 不再有新值；队列中的值仍可接收 |
| `ch.len()`、`ch.is_empty()`、`ch.is_closed()` | 查看队列 |

每个线程用 `clone()` 得到自己的句柄。使用已经移入线程的句柄是 E0901。`T` 必须是 `Send`；通道外面不需要再套 `Arc`。

`recv` 会阻塞整个线程以及其上的所有异步任务。同一线程的任务之间请用 `std/async/channel`
（[ASYNC_AWAIT.md](./ASYNC_AWAIT.md#任务之间的通道和锁)）。

### 自动关闭的通道

有多个生产者时，很难说该由谁调用 `close()`。`Channel(T).receiver(n)` 返回新队列唯一的 `Receiver`，
`rx.sender()` 和 `tx.clone()` 产生 `Sender`，队列会数它们的个数。最后一个被丢弃时，通道关闭：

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
    }); // 线程结束时丢弃它的 `tx`
  });
  (mut(sum) : i32) = i32(0);
  while(true, {
    match(
      rx.recv(),
      .Ok(v) => {
        sum = (sum + v);
      },
      .Err(_) => break // 所有发送端都已不在
    );
  });
  println(`${sum}`); // 14
});
export(main);
```

`Receiver` 被丢弃后，之后的每次 `send` 都返回带着原值的 `.Err`。一个队列只有一个 `Receiver`，它没有
`clone`。`Channel(T).pair(n)` 返回 `(tx, rx)`。

## 什么可以跨越线程

线程或线程池任务的闭包，以及经过通道的值，都必须是 `Send`。编译器会检查（E0602）：

- **是 `Send`**：数值、`bool`、`String`；字段都是 `Send` 的结构体、枚举、元组和数组；元素是 `Send` 的
  `std/collections` 集合；`T` 既是 `Send` 又是 `Sync` 时的 `Arc(T)`；`std/sync` 的类型。
- **不是 `Send`**：`Rc(T)`（它的计数不是原子的）以及任何含有它的东西；引用；裸指针；`Io` 和 `JoinHandle`；约束里没有 `Send`
  的 `Dyn(Trait)`。

```yo expect=E0602
{ Thread } :: import("std/thread");

main :: (fn() -> unit)({
  node := Rc.new(i32(42));
  t := Thread(i32).spawn({ node }(io : Io) => node.*); // `Rc` 留在自己的线程上
  _n := t.join();
});
export(main);
```

要让多个线程读同一份数据，把它放进 `Arc`；要让它们修改，放进 `Arc(Mutex(T))` 或原子类型。完整的规则见
[THREAD_SAFETY.md](./THREAD_SAFETY.md)。

## WebAssembly

在 `wasm32-unknown-emscripten` 下，线程是共享程序内存的 Web Worker。浏览器只在跨源隔离的页面上允许它。`wasm32-wasip1`
没有线程：`Thread(T).spawn` 和线程池的 `spawn` 立即在调用线程上运行闭包（[WASM.md](./WASM.md)）。
