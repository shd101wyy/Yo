# Async/Await — Yo 的单线程并发模型

## 设计理念

Yo 使用 **async/await 状态机变换**来实现高效的**单线程并发**。这是一种无栈协程模型，类似于 JavaScript 的事件循环——所有异步代码都在与调用方**相同的线程**上运行。

**核心思想**：`io.async`/`io.await` 提供的是**并发**（交替执行），而非**并行**（同时执行）。如需并行执行，请参阅 `PARALLELISM.md`，其中介绍了 `Thread(T).spawn`（std/thread）和工作线程池，用于隔离的多线程执行。

```yo
{ yield_now } :: import("std/async/waker");

// 所有异步代码运行在同一线程上
main :: (fn(io : Io) -> unit)({
  task1 := io.async((io : Io) => {
    io.await(yield_now(io), io);
    return(i32(1));
  });
  task2 := io.async((io : Io) => {
    io.await(yield_now(io), io);
    return(i32(2));
  });
  // spawn 启动两个任务但不等待完成，返回 JoinHandle
  handle1 := io.spawn(task1, io);
  handle2 := io.spawn(task2, io);
  // 通过 handle 等待并提取结果（Option(T)）
  result1 := handle1.await(io);
  result2 := handle2.await(io);
});
export(main);
```

## 并发 vs 并行

| 概念     | 机制                  | 描述                         |
| -------- | --------------------- | ---------------------------- |
| **并发** | `io.async`/`io.await` | 多个任务在同一线程上交替执行 |
| **并行** | `Thread(T).spawn`     | 多个任务在不同线程上同时执行 |

```yo
{ Thread } :: import("std/thread");

// 并发：同一线程，交替执行
main :: (fn(io : Io) -> unit)({
  a := io.async((io : Io) => { /* ... */ });
  b := io.async((io : Io) => { /* ... */ });
  ha := io.spawn(a, io); // 启动 a 但不等待（消耗 a，返回它的 JoinHandle）
  hb := io.spawn(b, io); // 启动 b 但不等待
  _ra := ha.await(io);
  _rb := hb.await(io);
});

// 并行：不同线程，真正的同时执行
thread := Thread(unit).spawn(io => {
  // 运行在不同的线程上，拥有自己独立的事件循环。
  // 隔离：只有 Send 值能越过线程边界。
  ();
});
thread.join();
```

## 执行模型：惰性启动

Yo 的 async 是编译器基于 `Io` 能力（`io : Io`）做的变换。异步任务是**惰性**的——在被显式 await 或 spawn 之前不会启动：

- `io.async(fn)` 创建一个**冷 Future**——函数体尚未执行
- `io.await(task)` 启动冷任务并顺序运行至完成
- `io.spawn(task)` 启动冷任务但**不等待**其完成，返回 `JoinHandle(T)`

```yo
{ yield_now } :: import("std/async/waker");
{ assert } :: import("std/assert");
{ RefCell } :: import("std/sync/refcell");

main :: (fn(io : Io) -> unit)({
  counter := Rc.new(RefCell(i32).new(i32(0)));

  // 惰性创建——两个任务都尚未启动
  task1 := io.async({ counter : Rc.clone(counter) }(io : Io) => {
    counter.*.replace_with(v => (v.* + i32(1))); // 启动时执行
    io.await(yield_now(io), io); // 让出控制权给事件循环
    counter.*.replace_with(v => (v.* + i32(1))); // 其他任务让出后恢复执行
  });

  task2 := io.async({ counter : Rc.clone(counter) }(io : Io) => {
    counter.*.replace_with(v => (v.* + i32(10)));
    io.await(yield_now(io), io);
    counter.*.replace_with(v => (v.* + i32(10)));
  });

  // 此时 counter 仍为 0——任务尚未启动
  assert(counter.*.with(v => v.*) == i32(0), "tasks are lazy");

  // spawn 启动两个任务但不等待：
  // 1. task1 运行：counter=0→1，让出
  // 2. task2 运行：counter=1→11，让出
  handle1 := io.spawn(task1, io);
  handle2 := io.spawn(task2, io);

  // handle.await 等待完成并返回 Option(T)：
  // 3. task1 恢复：counter=11→12
  // 4. task2 恢复：counter=12→22
  handle1.await(io);
  handle2.await(io);

  assert(counter.*.with(v => v.*) == i32(22), "both tasks interleaved and completed");
});
export(main);
```

**与急切模型（C#、C++）的关键区别：**

- 急切模型：`let f = async_fn()` 立即运行直到第一个 `await`
- 惰性模型（当前）：`task := io.async(fn)` 在 `io.await(task)` 或 `io.spawn(task)` 之前不会执行

## 设计动机

### 为什么选择单线程异步？

1. **简单性**：无需考虑线程安全，异步不需要 Send trait
2. **无数据竞争**：所有异步代码在同一线程上运行
3. **内存高效**：每个任务的状态机只需约 100-500 字节
4. **海量并发**：可处理数百万个并发任务
5. **零成本抽象**：编译期进行状态机变换
6. **熟悉的模型**：类似 JavaScript 的事件循环——经过验证且直观
7. **无需原子操作**：引用计数不需要原子操作
8. **显式能力**：通过 `io : Io` 显式声明 Io 能力

### 为什么不用多线程异步？

把已启动的任务在线程之间迁移的多线程异步（Rust tokio 的多线程运行时、C# 在线程池上恢复的续体）需要三样 Yo 目前没有的东西：

- 根据每个 await 处仍存活的全部值推断 future 的 `Send`；
- 运行时中的原子任务对象（状态机的计数、状态与续体槽位、就绪队列）；
- 不再绑定到单个事件循环的 `Io`。

Yo 为每个线程保留一个无锁事件循环，并通过 `Thread(T).spawn` 和 `ThreadPool` 并行执行尚未启动的 `Send` 任务（`PARALLELISM.md`）。基于 `Send` 的迁移式执行器是推迟而非否决。

## 语言语法

```yo
{ yield_now } :: import("std/async/waker");

// 异步任务创建（惰性——在 await/spawn 之前不会运行）
task := io.async((io : Io) => {
  io.await(yield_now(io), io); // 让出控制权给事件循环
  return(i32(42));
});

// 顺序 await：启动任务，运行至完成
result := io.await(task, io);

// 并发：spawn 启动任务但不等待，返回 JoinHandle(T)
handle1 := io.spawn(task1, io);
handle2 := io.spawn(task2, io);
handle3 := io.spawn(task3, io);

// 然后通过 handle.await 提取结果，类型为 Option(T)
r1 := handle1.await(io);
r2 := handle2.await(io);
r3 := handle3.await(io);
```

### Io 效应与 Using

异步操作需要 `Io` 效应，通过 `io : Io` 传递：

```yo
{ yield_now } :: import("std/async/waker");

// main 函数接收 Io 效应
main :: (fn(io : Io) -> unit)({
  task := io.async((io : Io) => {
    // 此处可使用 io.await、io.async、io.spawn
    io.await(yield_now(io), io);
  });
  io.await(task, io);
});
export(main);

// 测试块自动提供 `io : Io`
test("my test", {
  task := io.async((io : Io) => { /* ... */ });
  io.await(task, io);
});
```

### `Io` 是一个值

`io : Io` 是事件循环及其反应器：一个不透明的上下文加一张操作表，就像
`Allocator` 是一个分配器那样。

```yo ignore
Io :: struct(ctx : ?*void, vtable : *IoVTable);
```

`main` 接收调用线程的原生 `Io`。`Thread` 或线程池任务拿到的是其工作线程的
`Io`。任务体看到的是等待它的一方在效应包中传入的 `io`。

每个会挂起或提交的操作都经过 `io`：`File.open`、`TcpListener.accept`、
`sleep`、`io.spawn`、`Park.new`、`fs/watch` 的 `watch`。普通的阻塞调用则不经过：
`println`、`Instant.now`、`sleep_blocking`。在公开模块之下，每个 `std/sys`
操作都把 `io` 作为最后一个参数并调用这张表（`std/sys/file` 的
`read(fd, buf, size, offset, io)`），所以调用方传入的 `Io` 决定了操作在哪个循环上运行。

测试可以给代码换一个不同的 `Io`，例如伪造时钟或模拟对端的 `Io`，它由原生值或
自己的表构建。不要在测试之外自己构造 `Io`：`Io.native()`（调用线程的原生
`Io`）需要 `pragma(Pragma.AllowUnsafe)`，它是为运行时的入口点而存在的。

### API

```yo ignore
io.async(fn)                  // 创建冷 Future（惰性，不会立即启动）
io.await(future, io)          // 消耗 Future：若为冷任务则启动，等待完成，返回（移出）结果
io.state(&future)             // 查询 Future 的当前状态（返回 FutureState）；借用它
io.spawn(future, io)          // 消耗冷 Future 并启动但不等待，返回 JoinHandle(T)
io.spawn(future, io, alloc : .Some(a)) // 同上，任务块从分配器 `a`（一个 `Allocator`）分配
handle.await(io)       // 消耗句柄：等待已 spawn 的任务，返回 Option(T)（unwind 时返回 .None）；阻塞等待，用于 main / 普通 fn
handle.join(io)        // 消耗句柄，得到同样 Option(T) 的 Future（std/async）：任务内部用这个
handle.state()         // 借用句柄：任务的 FutureState（is_finished()、abort()、as_ptr() 同样借用）
yield_now()                   // （std/async/waker）创建预完成的 Future（将控制权让给事件循环）
```

**重要规则**：

1. `io.async(fn)` 创建**惰性** Future——函数体在 await 或 spawn 之前不会执行
2. `io.await(future)` 启动冷 Future 并顺序运行至完成
3. `io.state(&future)` 返回当前 `FutureState`，不会阻塞或启动 Future
4. `io.spawn(future)` 消耗冷 Future 并启动但不等待——返回 `JoinHandle(T)` 以便后续 await
5. `handle.await(io)` 等待已 spawn 的任务，返回 `Option(T)`——完成时返回 `.Some(result)`，unwind（中止）时返回 `.None`。`JoinHandle` 是只可移动的值：`await` 和 `join` 消耗它，`state`、`is_finished`、`abort` 和 `as_ptr` 借用它。挂起点是写在 `io.async` 体里的 `io.await`；任务所调用的函数内部的 `io.await` 会阻塞，而不是挂起
6. Future 是**只可移动**的值：`io.await` 和 `io.spawn` 消耗它，因此已中止的任务只能通过它的 `JoinHandle` 访问，读出 `.None`
7. 所有异步代码运行在**同一线程**上——不会创建新线程
8. `yield_now()` 挂起当前任务，将控制权让给事件循环中其他就绪的任务
9. Future 只 await **一次**：第二次 `io.await`（或 `io.spawn` 之后再 await）是 E0901。`JoinHandle` 也一样：第二次 `await` 或 `join` 是 E0901。多个任务都需要的结果只 join 一次再共享（`Rc(T)`、channel）
10. 任务 await 期间被中止的 Future 会把中止传播给该任务（见"已中止的 Future"），而中止任务也会中止它正在 await 的 Future
11. `io.spawn(future, e)` 在返回之前会**内联运行任务直到它的第一个挂起点**；spawn 本身不是调用方的挂起点
12. 效应包 `e` 在 Future **冷启动时被复制进 Future**（第一次 `io.await` 或 `io.spawn`）；函数体就运行在这个包之下。由于一个包会启动许多 Future，包的每个字段都必须可以隐式复制：只能移动的字段、或没有 `Copy` 的纯数据字段，在 `io.await`/`io.spawn` 处报错（§3.13 A6），计数句柄（`Rc` 或 `Arc` 字段）也一样：效应包不持有任何拥有的值。共享状态通过任务的捕获列表传给任务（`io.async({ st : Rc.clone(st) }(e : Io) => ...)`），或作为效应调用的参数传给处理器。

### 执行模型

```yo
// 三个任务全部运行在同一线程上
main :: (fn(io : Io) -> unit)({
  // 惰性——任务为冷状态，尚未运行
  t1 := io.async((io : Io) => { /* task1 的函数体 */ });
  t2 := io.async((io : Io) => { /* task2 的函数体 */ });
  t3 := io.async((io : Io) => { /* task3 的函数体 */ });

  // spawn 启动每个任务但不等待：
  // - t1 运行到第一个 yield，挂起
  // - t2 运行到第一个 yield，挂起
  // - t3 运行到第一个 yield，挂起
  h1 := io.spawn(t1, io);
  h2 := io.spawn(t2, io);
  h3 := io.spawn(t3, io);

  // handle.await 等待完成并返回 Option(T)：
  // - 事件循环以轮询方式恢复 t1、t2、t3
  r1 := h1.await(io);
  r2 := h2.await(io);
  r3 := h3.await(io);
});
```

### Future 类型

```yo
// `io.async(fn)` 返回 `Impl(Future(T, E))`：闭包捕获的值。对它的第一次 `io.await` 或
// `io.spawn` 才分配状态机，状态机存储：
//   - state: int（0 = 冷，1..N = 中间状态，-1 = 已完成，-2 = 已中止）
//   - continuation_fn / continuation_sm（完成后恢复谁）
//   - result: T（完成时的结果；unit 类型省略）
//   - 捕获的变量 + 跨 await 点的局部变量
// 丢弃一个从未启动的 Future 只丢弃它的捕获，不会创建状态机。
```

`Future` 不能出现在 `Dyn` 中：`Dyn(Future(T, E))` 在任何位置都是 E0614。单个 future 的类型写作 `Impl(Future(T))`（参数或返回值）。要把多个不同的 future 放进同一个集合，就把它们装箱，保存为 `ArrayList(BoxFuture(T))`（见下文）；如果它们已经在运行，就保存它们的句柄：逐个 spawn，保存在 `ArrayList(JoinHandle(T))` 中，`join_all` 和 `race` 接受这个列表。

```yo
{ ArrayList } :: import("std/collections/array-list");
{ join_all } :: import("std/async");
one :: (fn(io : Io) -> Impl(Future(i32, Io)))(io.async((io : Io) => i32(1)));
add :: (fn(n : i32, io : Io) -> Impl(Future(i32, Io)))(io.async({ n }(io : Io) => (n + i32(1))));
main :: (fn(io : Io) -> unit)({
  mut(hs) := ArrayList(JoinHandle(i32)).new();
  hs.push(io.spawn(one(io), io));
  hs.push(io.spawn(add(i32(41), io), io));
  rs := io.await(join_all(hs, io), io); // ArrayList(Option(i32))：.Some(1)、.Some(42)
});
export(main);
```

#### 一个位置一个 future，以及 `BoxFuture`

`Impl(Future(T))` 是在编译期选定的一个具体 future，与每个 `Impl(Trait)` 一样：每个 `io.async`
块都是一个独立的类型。一个会持有两个不同块的 future 的位置是错误，其修复方式是被擦除的 future：

- `cond` 或 `match` 的两个分支、被重新赋值的局部变量，或同一函数的两个 `return`，让一个位置接收了
  两个不同的 future（E0630）；
- 类型为 `Impl(Future(T))` 的结构体字段（E0631）；
- 返回 `Impl(Future(T))` 的 `Dyn(Fn(...))` 或 `Dyn` 方法，以及为参数、返回值、绑定、字段或类型实参
  写出的函数指针类型 `fn(...) -> Impl(Future(T))`（E0632）。`Impl(Fn(...) -> Impl(Future(T)))`
  参数是在每次调用处特化的一个闭包或函数，可以接受；
- 按值 await 自身的 `io.async` future，无论直接还是经由其他 future（E0936）：它的帧会包含它自己的帧。

`BoxFuture(T)` 可以持有任何输出为 `T` 的 future：它是指向一个按任务布局的块的单个拥有指针，这个块
自带函数表，因此它不是 `Dyn`（对应 Rust 的 `Pin<Box<dyn Future<Output = T>>>`）。`BoxFuture.new(f)`
分配这个块并把 `f` 的捕获移入，但不启动它；`alloc : .Some(a)` 把块放在分配器 `a` 中。
`io.await(b)` 在它的块中启动它，`io.spawn(b)` 把这个块直接变成任务而不再分配，未启动就被丢弃的
box 会丢弃 `f` 的捕获并释放块。递归调用需要装箱，`yo fix` 会为 E0936 写出这个修复：

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
{ yield_now } :: import("std/async/waker");

one :: (fn(io : Io) -> Impl(Future(i32)))(io.async((io : Io) => i32(1)));
later :: (fn(n : i32, io : Io) -> Impl(Future(i32)))(
  io.async({ n }(io : Io) => {
    io.await(yield_now(io));
    n + i32(1)
  })
);
fib :: (fn(n : i32, io : Io) -> Impl(Future(i32)))(
  io.async({ n }(io : Io) => cond(
    (n < i32(2)) => n,
    true => (io.await(BoxFuture.new(fib(n - i32(1), io))) + io.await(BoxFuture.new(fib(n - i32(2), io))))
  ))
);

main :: (fn(io : Io) -> unit)({
  mut(jobs) := ArrayList(BoxFuture(i32)).new(); // 两个不同的体，尚未启动
  jobs.push(BoxFuture.new(one(io)));
  jobs.push(BoxFuture.new(later(i32(41), io)));
  (mut(sum) : i32) = i32(0);
  while(true, {
    match(
      jobs.pop(),
      .Some(b) => {
        sum = (sum + io.await(b));
      },
      .None => break
    );
  });
  println(`${sum} ${io.await(fib(i32(10), io))}`); // 43 55
});
export(main);
```

#### 带效应的 Future

`Future(T)` 可以携带效应行，即任务接收的能力集合。形态为：

```yo ignore
Future(T)        // 无效应
Future(T, E)     // 携带效应包 E 的 Future，产出 T
```

`E` 是单个类型——通常是一个把异步体所需的所有效应（处理器字段加上类似
`Io` 的记录）打包到一起的 struct。作者自行把效应打包；语言不会再把多个
类型参数拼接为效应集合。

```yo
// 一个把异步任务所需的全部效应打包在一起的 struct。
TaskCtx :: struct(io : Io, raise : Raise, log : Log);
```

**匹配规则**

1. **按效应包类型相等。** 当 `E1` 与 `E2` 兼容时，`Future(T, E1)` 与
   `Future(T, E2)` 匹配。不存在「顺序无关的集合匹配」——没有集合，
   只有一个效应包。
2. **`Future(T)` 表示 `Io` 行。** 返回 `io.async((io : Io) => ...)` 的函数
   可以写成 `-> Impl(Future(T))`，也可以写成 `-> Impl(Future(T, Io))`；两种
   写法都被接受，通过 `Future(T)` 类型进行的 await 或 spawn 会把调用处的
   `Io` 交给任务。效应包中除 `Io` 之外还有别的内容（处理器）的 future，在传递时
   的每个类型中都保留其效应包：把它视为 `Future(T)` 是 `yo check` 错误
   （E0605），因为这个视图只能提供一个 `Io`。类型中不带效应包的 future（原始
   `IoFuture`）与任意 `E` 的 `Future(T, E)` 兼容：它不读取效应包。
   `io.await(f)` 与 `io.spawn(f)` 以接收者作为效应包：`io.await(f)` 就是
   `io.await(f, io)`。`sleep`、`yield_now`、`Interval.tick`、`Mutex.lock`、
   `Mutex.with_lock` 以及通道的 `send` 和 `recv` 都返回
   `Impl(Future(T, Io))`，因此效应包是 struct 的任务用该 struct 的 `Io` 来
   await 它们：`ctx.io.await(sleep(d, ctx.io))`。`yo fix --future-io-row`
   会把 `Future(T, Io)` 改写为 `Future(T)`，并在 `b` 为 `Io` 时把
   `a.await(f, b)` 改写为 `b.await(f)`。
3. **使用 await 的异步体需要 Io。** 任何调用 `io.await` / `yield_now`
   的异步体都需要在效应包中包含 `Io`，因此效应包 struct 通常会有一个
   `io : Io` 字段。

**示例：通过 async 传递打包后的效应**

```yo
{ yield_now } :: import("std/async/waker");
{ println } :: import("std/fmt");
{ String } :: import("std/string");

Raise :: (ctl(msg : String) -> i32);
Log :: (fn(msg : String) -> unit);
TaskCtx :: struct(io : Io, raise : Raise, log : Log);

main :: (fn(io : Io) -> unit)({
  (raise : Raise) = (
    msg -> {
      return(i32(0));
    }
  );
  (log : Log) = (
    msg -> {
      println(&msg);
    }
  );
  ctx := TaskCtx(io : io, raise : raise, log : log);

  (task : Impl(Future(i32, TaskCtx))) = io.async((e : TaskCtx) => {
    e.log(`doing work`);
    r := e.raise(`recoverable`);
    e.io.await(yield_now(e.io), e.io);
    r + i32(42)
  });

  result := io.await(task, ctx);
  println(`result ${result}`);
});
export(main);
```

`Io` 效应记录本身就是一个普通的 struct，两个字（`ctx` 和 `vtable`，见
“`Io` 是一个值”），它像其他字段一样放在效应包里。`io.async`、`io.await`、
`io.state` 和 `io.spawn` 是它的方法，绑定到编译器自己的操作：

```yo ignore
impl(
  Io,
  async : __yo_io_async,   // (action : Impl(FnOnce(e : E) -> T)) -> Impl(Future(T, E))
  await : __yo_io_await,   // (fut : Impl(Future(T, E)), e : E) -> T
  state : __yo_io_state,   // (fut : &Impl(Future(T, E))) -> FutureState
  spawn : __yo_io_spawn,   // (fut : Impl(Future(T, E)), e : E) -> JoinHandle(T)
  native : __yo_io_native  // () -> Io，需要 pragma(Pragma.AllowUnsafe)
);
```

为什么需要堆分配？

- Future 可以在 `await` 处挂起并在稍后恢复；状态机必须在当前 C 栈帧返回后仍有稳定的地址。
- 运行时将续体排入队列，形式为 `(resume_fn, state_machine_ptr)`，因此状态机必须比调度点存活更久。

这是一个实现选择，而非语义上的必要要求。

### Future 只 await 一次

Future 是只能移动的值。`io.await(f, io)` 和 `io.spawn(f, io)` 会消耗 `f`，因此每个 Future 只能被 await 或 spawn 一次；`io.await` 把结果移出，所以结果类型也可以是只能移动的类型。第二次 await 是 E0901：

```yo
{ assert } :: import("std/assert");

main :: (fn(io : Io) -> unit)({
  task := io.async((io : Io) => i32(42));
  result := io.await(task, io);
  assert(result == i32(42), "the await moves the result out");
  // io.await(task, io); // E0901：`task` 已被上面的 await 移走
});
export(main);
```

`io.state(&f)` 借用 Future，在它被消耗之前可以调用任意多次。多个任务都需要的结果只计算一次再共享：在一处 await，然后以 `Rc(T)` 共享该值，或通过 channel 发送。

### 借用的 Future

`io.async` 的函数体可以借用而不是拥有：在捕获列表里写出借用（`{ &x }`、`{ &mut x }`）。这样得到的 Future 是**二等值**，与借用的闭包一样：

- 它可以在创建处被 await，作为 `io.await` 的操作数（直接作为操作数，或作为 `if`/`cond`/`match` 分支的值、块的末尾表达式）；
- 它可以作为组合器的操作数，即按值参数和结果都是 Future 的泛型函数（`both(a, b, io)`，参数类型为 `Impl(Future(A, Io))` 和 `Impl(Future(B, Io))`）：组合器自己的 Future 随之借用其操作数所借用的位置，并同样遵守这些规则。操作数可以是已绑定的 Future：`s := select(f, g, io)` 会把 `f` 冻结的位置一直冻结到 `s` 的最后一次使用。同一调用的两个操作数在任一方为 `&mut` 时不能借出重叠的位置（E0910，决定 38 B）；对同一位置的两个 `&` 借用是允许的。结果不是 Future 的函数的按值 Future 参数，以及非泛型函数的按值 Future 参数（其函数体只在定义处检查一次，其 Future 无法携带操作数的借用），仍然拒绝它（E0909）。泛型组合器可以返回其操作数的值：仅通过 `Impl(Future(T, E))` 参数绑定的 `T` 会在调用的特化处解析，因此 `io.async({ op }(io : Io) => io.await(op, io))` 会以操作数自己的 `T` 交回其结果（`issues/fixed/2026-10-16-awaiting-a-future-parameter-typed-by-a-generic-binder-emits-a-void-pointer-result.md`）。`std/async` 的 `timeout` 和 `select` 就是这样的组合器（见[借用的 Future 上的超时与 select](#借用的-future-上的超时与-select)）；
- 当它借用的每个位置都是某个函数自己的 `&`/`&mut` 参数时，该函数可以返回它，因为调用方借出的位置比它活得久。`&T` 参数要通过函数体自己的捕获列表借用（`{ &c }`）；只通过所捕获的闭包间接借用 `&T` 参数的 Future 被返回时是 E0909。函数经由 `&Impl(Fn(...))` 参数借到的借用闭包算作该参数（`m.with_lock({ &s }(v : &mut i64) => ..., io)`）；
- 它可以用 `:=` 绑定。与局部借用一样，绑定从声明处到 Future 的最后一次使用冻结 Future 借用的每个位置，每个位置按其被借出时的方式冻结：`f := bump(&mut c, io);` 之后、`io.await(f, io)` 之前写 `c` 是 E0911，先 await 则没有问题（Future 的类型是 `Future(T, E, p)`，`p` 是它所借用内容的 origin）。函数也可以返回另一个调用在其自身参数上创建的 Future（`f(c : &mut C, io)` 返回 `bump(&mut c.*, io)`）；
- 它不能通过 `match` 分支的模式绑定、用 `=` 重新赋值、用 `_ := ...` 丢弃、存储、被逃逸的闭包捕获或被 spawn（E0909），借用了函数局部变量的 Future 不能被返回（E0912）；
- 它所在 `io.await` 的效应包必须是一个位置（`io`、`self.io`），而不是会运行代码的表达式：效应包在 Future 创建之后求值，否则可能移动或覆盖 Future 借用的位置（E0910）；
- 调用的接收者和各个参数一经求值，它们借出的位置就由 Future 持有，因此同一调用中靠后的参数不能移动被借出的位置、给它赋值或再次以 `&mut` 借出它（`bump_by(&mut c, take(c), io)`，以及 `touch` 为 `&mut self` 方法时的 `bump_by(&mut c, c.touch(), io)`，都是 E0910）。请在语句之前算好这样的参数。普通调用同样拒绝这三种写法，只是它的借用随调用结束（[OWNERSHIP_AND_BORROWING.md](./OWNERSHIP_AND_BORROWING.md#两阶段借用与参数重叠)）。

通过函数值（函数类型的局部变量或参数）进行的调用无法显示其 Future 借用了什么，因此假定它的 Future 借用了该调用用 `&`/`&mut` 借出的每个位置：`fp := bump; f := fp(&mut c, io);` 与直接调用一样，在 `f` 最后一次使用之前冻结 `c`。

通过 `Dyn` 的调用经由虚表进行，而虚表中的 Future 类型不携带任何借用，所以如果某个类型的 trait 方法返回借用的 Future，这个类型就不能转换为该 trait 的 `Dyn`：此时 `dyn(...)` 是 E0909。请在具体类型上调用该方法，或通过泛型 `Impl(Trait)` 参数调用，或者让方法里的 `io.async` 按值捕获所需的值；这样通过 `Dyn` 得到的 Future 就是一等值，可以绑定或 spawn。

```yo
{ assert } :: import("std/assert");

Counter :: struct(n : i32);
bump :: (fn(c : &mut Counter, io : Io) -> Impl(Future(unit, Io)))(
  io.async({ c : &mut c.* }(io : Io) => {
    c.n = (c.n + i32(1));
  })
);

main :: (fn(io : Io) -> unit)({
  mut(c) := Counter(n : i32(0));
  io.await(bump(&mut c, io), io);
  io.await(bump(&mut c, io), io);
  assert(c.n == i32(2), "each await writes through the lent `&mut`");
  f := bump(&mut c, io);
  // c.n = i32(5); // E0911：在 `f` 最后一次使用之前 `c` 被冻结
  io.await(f, io);
  assert(c.n == i32(3), "the bound Future ran at its await");
});
export(main);
```

借给借用的 Future 的位置不能经过 `Rc`、指针或对集合的索引（`h` 为 `Rc` 时的 `io.await(count(&h.*.items, io), io)`，以及 `io.await(bump(&mut xs(i), io), io)`，都是 E0909）：这个借用跨越挂起点持续存在，期间另一个任务通过它自己的句柄写入或重新分配时没有任何检查能发现。改为借出句柄，在 Future 内每次使用时读取 `h.*.items`，或者让任务拥有这个值。固定大小数组的元素属于数组自身的存储，可以借出。

对共享借用而言，`Rc` 与 `Arc` 解引用是例外：安全代码中没有任何句柄会写入 `Rc` 的载荷（E0919）或 `Arc` 的载荷（它的状态只通过其内部的 `Mutex` 或原子类型改变，与 Rust 相同；`a.*.o.take()` 这类标准库修改方法与直接写入一样被拒绝，因为每个被调用者都按它实际写入的内容来判断），而任务自己的句柄让载荷保持存活。所以当 `a : Arc(Mutex(T))` 时，`io.await(a.*.lock(io), io)` 是允许的；`r : Rc(S)` 时的 `io.await(count(&r.*.items, io), io)`，以及只经过 `Rc` 和 `Arc` 解引用的路径（`Rc.new(Arc.new(m))`）也都允许。经由两者之一的 `&mut` 借用仍被拒绝：`Rc` 是 E0919，`Arc` 是 E0909。

借出的位置也不能以可变的模块级绑定 `mut(G)` 或 `thread_local(mut(x))` 为根，经过 `Arc` 解引用也不例外（模块级 `mut(G) := ...` 时，`io.await(bump(&mut G, io), io)` 是 E0909，`io.await(tenfold(&G, io), io)` 也是；`mut(G) := Arc.new(...)` 时的 `io.await(peek(&G.*, io), io)` 同样如此）：同一线程上的任何任务都能按名字访问该绑定，并在本任务等待期间重新给它赋值，从而释放 Future 所借用的值。请借出一个局部副本，或在 Future 内按名字读取这个全局变量，每次使用都会读到它的当前值。未用 `mut` 声明的全局变量是不可变的（决策 47），因此它的 `&G` 可以借给借用的 Future；句柄全局变量背后存储中的位置仍遵循 E0916 的句柄规则。`::` 常量没有可改变的运行时存储，可以借出。

### 中止的 Future

当处理器在异步任务内调用 `unwind` 时，Future 被标记为**已中止**（内部状态 = -2）。任务的剩余部分不再运行，不会存储结果。

**使用 `io.await`**：中止会传播给等待者。在 `io.async` 体内，正在等待的任务随之被中止，
所以更上层的 `JoinHandle.await` 或 `join` 读出 `.None`。在普通 `fn` 中，正在等待的函数接管
这次 unwind：若该函数自己安装了处理器则在此捕获，否则逃逸到调用方，一直到 `main`——逃逸到
那里会打印 `unhandled effect unwind escaped to top level` 并终止。无论 Future 是在 await
开始之前还是等待期间被中止，也无论它的类型是否带有效应包，规则都一样。

**使用 `handle.await`**：`JoinHandle.await` 返回 `Option(T)`——中止时返回 `.None`，安全地捕获 unwind：

```yo
{ yield_now } :: import("std/async/waker");
{ assert } :: import("std/assert");
{ String } :: import("std/string");

main :: (fn(io : Io) -> unit)({
  Raise :: (ctl(generic(T : Type), msg : String) -> T);
  Ctx :: struct(io : Io, raise : Raise);
  task := io.async((ctx : Ctx) => {
    ctx.io.await(yield_now(ctx.io), ctx.io);
    ctx.raise(`something went wrong`);
    return(i32(42));
  });

  // `spawn`/`await` 只接受一个效应参数。需要多个效应时，
  // 把它们打包进一个 struct 再传入。
  (raise : Raise) =
    (
      msg -> {
        unwind(());
      }
    );
  handle := io.spawn(task, .{ io, raise });
  result := handle.await(io);
  // result 是 Option(i32).None——任务已被中止
  assert(result.is_none(), "aborted task returns None");
});
export(main);
```

### 取消任务

`handle.abort()` 取消一个已 spawn 的任务。任务被标记为中止（-2），而且取消是
**结构化的**：任务当前挂起所等待的东西会随它一起被取消。

- 挂起中的 I/O 操作或定时器会在操作系统层面被取消，前提是后端有取消路径（所有
  平台的定时器；Linux 上的 epoll 与 io_uring 描述符和数据报操作；macOS 上停在
  kqueue 中的描述符操作；Windows 上的 socket 操作）。没有取消路径的操作会运行到
  完成，而任务保持中止状态。
- 只有当任何操作都不会再触碰任务的内存时，任务才会被释放。epoll 和 kqueue 会立即
  收回操作；io_uring 和 Windows 只是请求取消，内核在报告操作结束之前仍会写入交给
  它的缓冲区。在那之前，任务以及所有正在 await 它的任务都连同局部变量一起保持分配。
  从中止那一刻起任务的状态就读作 `Aborted`，而对它的 `JoinHandle.await` 或 join
  会在操作结束后返回：被取消的读取只需事件循环转一圈。没有取消路径的操作会让任务
  一直保留到它完成。
- 任务正在 await 的子 Future 会被递归地中止，前提是它是由该任务启动的：匿名的
  `io.await(child(io), io)`，或由这次 await 冷启动的具名 future。由别人启动的具名
  future 可能被其他等待者共享，所以它会继续运行。
- 直接 spawn 的原始 `IoFuture` 也以同样方式被取消，它的 handle 在操作本该完成的
  时间之后仍读出 `.None`。它的缓冲区属于传入指针的一方：在操作结束之前要让它保持有效。
- 停在 `Mutex` 或 `Channel` 上的任务会离开等待队列。下一次 `unlock` 或 `send`
  会跳过这个已死的等待者，把锁或消息交给一个存活的等待者；锁已经移交给它的任务
  会在它的最后一个引用消失时把锁继续交给下一个等待者，不会丢失任何东西。
- 所有正在 await 这个被中止任务的任务都会被唤醒。中止发生时**正在等待**的
  `io.await` 会让它自己所在的任务也中止，因此更上层的 `JoinHandle.await` 读到
  `.None`。对一个**已经**中止的 Future 发起 `io.await` 的行为与此相同。

中止会立即 drop 任务的局部变量（从最新声明的开始），前提是任务挂起所在的操作已经停止；
之后才唤醒等待它的任务。如果某个局部变量的 drop 中止了一个不能立即停止的东西（例如
io_uring 仍在完成其读取的 `select` 或 `timeout` 操作数），任务就停在那里：它保持分配，
状态仍读作 `Aborted`，等那个操作数结束后再 drop 其余的局部变量。因此，对被中止任务的
`JoinHandle.await` 或 join 返回时，任务的每个局部变量都已被 drop，它启动的任何操作都不会
再访问内存。

```yo
{ sleep } :: import("std/sys/timer");

f := io.async((io : Io) => {
  io.await(sleep(u64(50), io), io);
  i32(7)
});
// 等待的任务拥有 `f`（捕获列表把它移入，§3.13 A1）。
a := io.async({ f }(io : Io) => io.await(f, io));
ha := io.spawn(a, io);
io.await(yield_now(io), io);
ha.abort();
// 中止等待方，也中止了它正在 await 的 Future。
assert(ha.await(io).is_none(), "the aborted task reads .None");
```

`std/async` 的 `timeout(fut, d, io)` 建立在 `abort` 之上：它把 Future 作为一个有作用域的
子任务运行；超时时，这个任务以及它所阻塞的一切都会被取消。已经 spawn 的任务通过它的 join
Future 来设置超时，即 `timeout(h.join(io), d, io)`，结果为 `Ok(Option(T))`。到期时它会丢弃
join Future 以及其中的句柄，从而让任务脱离（detach）：任务会继续运行，与 Tokio 中被丢弃的
`JoinHandle` 相同。若希望到期时取消这项工作，请直接把工作自己的 Future 交给 `timeout`，而不要
先 spawn 它。在 §3.13 A4 之前，`timeout` 接受的是 `JoinHandle`，并在到期时 abort 该任务。

**Future 状态机的状态：**

| 状态值 | 含义                                      | `FutureState` 枚举值    |
| ------ | ----------------------------------------- | ----------------------- |
| 0      | 冷——尚未启动                              | `FutureState.Cold`      |
| 1..N   | 中间状态——在 await/yield 点挂起           | `FutureState.Running`   |
| -1     | 已完成——结果可用                          | `FutureState.Completed` |
| -2     | 已中止——效应处理器调用了 `unwind`，无结果 | `FutureState.Aborted`   |

### 查询 Future 状态

`io.state(future)` 返回当前 `FutureState`，不会阻塞或启动 Future。适用于轮询或诊断：

```yo
FutureState :: enum(
  Cold = 0,
  // 冷——尚未启动
  Running = 1,
  // 执行中——在 await/yield 点挂起
  Completed = -1,
  // 已完成——结果可用
  Aborted = -2 // 已中止——效应处理器调用了 unwind
);
```

```yo
{ assert } :: import("std/assert");
{ yield_now } :: import("std/async/waker");

main :: (fn(io : Io) -> unit)({
  task := io.async((io : Io) => {
    io.await(yield_now(io), io);
    return(i32(42));
  });

  // 启动前：Cold
  assert(io.state(&task) == FutureState.Cold, "cold future is Cold");

  // spawn 消耗 Future，并把任务运行到它的 `yield_now`；之后由它的句柄读取任务状态。
  h := io.spawn(task, io);
  assert(h.state() == FutureState.Running, "suspended task is Running");

  // 任务结束后：Completed
  io.await(yield_now(io), io);
  assert(h.state() == FutureState.Completed, "done task is Completed");
  r := h.await(io);
  assert(r == .Some(i32(42)), "the handle yields the result");
});
export(main);
```

**要点：**

- `io.state` 是对 Future 内部状态字段的**非阻塞**、**同步**读取
- 原始状态机值 1..N（中间挂起状态）全部映射为 `FutureState.Running`
- `io.state` **不会**启动冷 Future——仅做观察
- 对同一 Future 多次调用 `io.state` 的结果是一致的

## 状态机变换

编译器在每个 `await` 点将异步函数变换为状态机。

### 变换示例

**输入的 Yo 代码：**

```yo
task := io.async((io : Io) => {
  response := io.await(http_get(url), io);
  data := io.await(response.read(), io);
  return(data);
});
```

**概念上的变换：**

1. **状态机结构体**：

   - 跟踪当前状态（0, 1, 2...）
   - 捕获函数参数（url）
   - 存储跨 await 点使用的局部变量（response, data）
   - 持有待处理的 Future

2. **Poll 函数**：

   - 每个状态对应一个 case 的 switch 语句
   - 状态 0：调用 http_get，检查是否就绪
   - 状态 1：提取 response 结果，调用 read，检查是否就绪
   - 状态 2：提取 data 结果，返回 Ready(data)

3. **Resume 函数（惰性启动）**：
   - 状态 0（冷）：Future 已创建但尚未启动
   - 当 `io.await` 或 `io.spawn` 触发首次 resume 时：
     - 状态 0：调用 http_get，检查是否就绪
     - 状态 1：提取 response 结果，调用 read，检查是否就绪
     - 状态 2：提取 data 结果，返回 Ready(data)
   - 在每个 yield/await 点，任务让出以确保公平性

### 要点

- 每个 `await` 变为一次状态转换
- 跨 `await` 使用的局部变量被捕获到状态结构体中
- Poll 函数是逐步推进各状态的 switch 语句
- 不涉及线程——所有轮询都在同一线程上进行

### `io.async` 内部 `await` 可以出现的位置

任何可以出现表达式的地方都可以。函数体只经过一次降级：每个 `await` 就在它被写下的位置
成为一个挂起点，任务也从那里恢复。每个局部变量、模式绑定和中间值都存放在任务本身之中，
因此跨越挂起点不会丢失任何东西。

```yo
cond(
  needs_write => {
    io.await(write_string(p, data, io), io);
  },
  true => ()
);
if(!io.await(exists(p, io), io), { ... }); // 在条件内部
cond(c1 => ..., io.await(f, io) => ..., true => ...); // 位于后面的 cond 分支
match(io.await(num(io), io), 42 => ..., _ => ...); // 作为 match 的被匹配值
x := add(io.await(a, io), io.await(b, io)); // 同一个表达式中的两个 await
while(io.await(more(io), io), { ... });
while(c, {
  t := io.await(f, io);
  i = t;
}, { ... }); // 三参数 while 的 step
```

求值顺序就是源代码顺序。在 `add(g(), io.await(f, io))` 中，`g()` 在任务挂起之前运行。
惰性求值得以保留：位于后面 `cond` 分支中、或 `&&` 右侧的 `await`，只有在该分支或操作数
被求值时才会运行。

这些都是真正的挂起：在一个被 await 的条件之前 spawn 的任务，会在进行 await 的任务挂起
期间运行。

## 编写 `io.async` 体：递归与等待任务

### 递归：按名字调用外层函数

在 `io.async` 的 lambda 内部，`recur` 指的是**这个 lambda**，而不是返回它的那个函数。
lambda 的签名是 `(io : Io) => …`，所以在那里写 `recur(n, io)` 会得到
`E0603: Argument count mismatch: expected 1 arguments, got 2`。应当按名字调用外层的
`::` 函数：

```yo
{ println } :: import("std/fmt");

count_down :: (fn(n : i32, io : Io) -> Impl(Future(i32, Io)))(
  io.async(
    (io : Io) =>
      cond(
        (n == i32(0)) => i32(0),
        true => (io.await(BoxFuture.new(count_down(n - i32(1), io))) + i32(1))
      )
  )
);

main :: (fn(io : Io) -> unit)({
  r := io.await(count_down(i32(10), io), io);
  println(`count_down(10) = ${r}`); // count_down(10) = 10
});
export(main);
```

递归调用被装箱（`BoxFuture.new`）：帧不能包含它自己的帧，所以未装箱的递归 await 是 E0936，
`yo fix` 会写出这个装箱。每一层都是一个独立的块，并且所有块都要存活到最内层那个完成为止，所以
内存随深度线性增长（不会栈溢出，因为块分配在堆上）。

当深度取决于数据时（目录树、图），改用显式的工作列表（worklist）：总共只有一个 future，
待处理的工作放在一个 `ArrayList` 里。

```yo
{ println } :: import("std/fmt");
{ yield_now } :: import("std/async/waker");
{ ArrayList } :: import("std/collections/array-list");

// 把 `n` 不断对半拆分，直到每块都是 1；每处理一块 await 一次。
count_leaves :: (fn(n : i32, io : Io) -> Impl(Future(i32, Io)))(
  io.async((io : Io) => {
    mut(stack) := ArrayList(i32).new();
    stack.push(n);
    (mut(leaves) : i32) = i32(0);
    while(stack.len() > usize(0), {
      cur := match(stack.pop(), .Some(k) => k, .None => i32(0));
      io.await(yield_now(io), io); // 代表每一项的 I/O
      cond(
        (cur > i32(1)) => {
          half := (cur / i32(2));
          stack.push(half);
          stack.push(cur - half);
        },
        true => {
          leaves = (leaves + i32(1));
        }
      );
    });
    leaves
  })
);

main :: (fn(io : Io) -> unit)({
  r := io.await(count_leaves(i32(1000), io), io);
  println(`leaves = ${r}`); // leaves = 1000
});
export(main);
```

同样的遍历处理 100,000 块时，峰值只有 4 MB。

### 在任务内部等待 spawn 出来的任务

`handle.await(io)` 是**阻塞等待**：它会反复驱动事件循环，直到对应的 handle 完成。
在 `main` 或任何普通 `fn` 里这正是你想要的。但在 `io.async` 体内部，它会**嵌套事件循环**：
正在等待的任务仍留在 C 栈上，由内层循环去运行其他任务；栈上位于它下面的任务在这次等待返回
之前都无法恢复执行，如果被等待的工作恰好依赖其中某个任务，程序就会死锁。设置
`YO_ASYNC_STRICT=1` 后这样的等待会确定性地 panic；`yo test` 在默认的 address sanitizer
下运行每个测试二进制时都会设置这个变量：

```
panic: a blocking await ran inside an async task: an io.await in a non-io.async function,
JoinHandle.await, or a std/async combinator (join_all/race/any/timeout) was called from a
spawned or awaited task. That nests the event loop and can deadlock. ...
```

任务内部应当使用 **`handle.join(io)`**（`std/async`）：它是一个 future，解析为同样的
`Option(T)`，并**挂起**正在等待的任务直到 handle 进入终态。`std/async` 的组合器
（`join_all`、`race`、`race_first`、`any`、`any_first`、`timeout`、`select`）也都是这种 future，
所以同一种写法在 `main` 和任务内部都适用：

```yo
{ println } :: import("std/fmt");
{ join_all } :: import("std/async");
{ yield_now } :: import("std/async/waker");
{ ArrayList } :: import("std/collections/array-list");

work :: (fn(id : i32, io : Io) -> Impl(Future(i32, Io)))(
  io.async((io : Io) => {
    (mut(k) : i32) = i32(0);
    while(k < i32(3), {
      io.await(yield_now(io), io);
      k = (k + i32(1));
    });
    id
  })
);

run_all :: (fn(io : Io) -> Impl(Future(i32, Io)))(
  io.async((io : Io) => {
    io.await(yield_now(io), io);
    mut(handles) := ArrayList(JoinHandle(i32)).new();
    handles.push(io.spawn(work(i32(1), io), io));
    handles.push(io.spawn(work(i32(2), io), io));
    // ✓ 真正的挂起点：这个任务等待期间其他任务照常运行
    outs := io.await(join_all(handles, io), io);
    (mut(sum) : i32) = i32(0);
    (mut(i) : usize) = usize(0);
    while(i < outs.len(), {
      match(
        outs(i),
        .Some(v) => {
          sum = (sum + v);
        },
        .None => ()
      );
      i = (i + usize(1));
    });
    // 单个 handle：同样的写法
    h := io.spawn(work(i32(3), io), io);
    match(
      io.await(h.join(io), io),
      .Some(v) => {
        sum = (sum + v);
      },
      .None => ()
    );
    sum
  })
);

main :: (fn(io : Io) -> unit)({
  n := io.await(run_all(io), io);
  println(`sum ${n}`); // sum 6，在 YO_ASYNC_STRICT=1 下也是如此
});
export(main);
```

`join` 会消耗句柄：结果从任务中移出，对已完成
任务的 `join` 会立即解析。`join_all`、`race_first` 和 `any_first` 同样消耗它们的句柄。`race` 和 `any` 按值接收列表，并连同下标一起把它交还：`(index, handles)`，
因此失败者仍然可以被 abort 或 join：

```yo ignore
(w, rest) := io.await(race(handles, io), io);
(i : usize) = usize(0);
while(i < rest.len(), i = (i + usize(1)), {
  if(i != w, {
    rest(i).abort(); // 失败者：通过交还的列表 abort 它
  });
});
```

这些等待之下是一个运行时原语：
一个由任务完成或中止来唤醒的 park future（通过任务的 `io` 创建的 park，加上
`std/sys/externs` 的 `__yo_join_wait_add`）；`race`、`timeout` 和 `select` 会把多个任务加到同一个等待上。

### 作用域子任务：`io.spawn_scoped`

`io.spawn_scoped(f)` 把 `f` 作为调用者任务的子任务启动，并返回 `ScopedJoinHandle(T)`。子任务运行在
启动它的帧中，所以 `f` 可以借用该帧的局部变量，而它的句柄绑定在这个帧上：

- 它直接写在行为 `Io`、且不捕获 unwind 的 `io.async` 体中（其他地方报 E0939；在接收处理器包的体中
  报 E0940）；
- 持有句柄的值（句柄本身、`h.join(io)` 返回的 future、捕获了 `h` 的块）可以用 `:=` 绑定、借出、
  join、await、被 `io.async` 体捕获或传给组合子的 future 槽位，但不能被返回、存储、装箱、赋给已有的
  位置或按值传到其他地方（E0909）；
- 在离开绑定它的块的每条路径上都要 join 它，即 `io.await(h.join(io))`；会把它丢弃的路径在那个出口
  （块的末尾、`return`、`break`、`continue`、`try`）报 E0938。若不再需要这项工作，先调用
  `h.abort()` 再 join：join 会等到子任务的 I/O 不再能写入它借用的内存；
- 句柄存活期间，`f` 借用的位置保持冻结。

被中止的父任务会在其中止遍历中丢弃句柄，这会中止子任务并等待它退出。必须比该帧活得更久的任务
用 `io.spawn(f)` 启动，它的 `JoinHandle` 可以被返回和存储。

```yo
{ assert } :: import("std/assert");
{ yield_now } :: import("std/async/waker");
_async :: import("std/async");

fill :: (fn(buf : &mut i32, io : Io) -> Impl(Future(unit)))(
  io.async({ buf : &mut buf.* }(io : Io) => {
    io.await(yield_now(io));
    buf.* = i32(42);
  })
);
outer :: (fn(io : Io) -> Impl(Future(i32)))(
  io.async((io : Io) => {
    mut(x) := i32(0);
    h := io.spawn_scoped(fill(&mut x, io)); // 子任务借用 `x`
    _r := io.await(h.join(io)); // 在再次读取 `x` 之前 join
    x
  })
);

main :: (fn(io : Io) -> unit)({
  assert(io.await(outer(io)) == i32(42), "子任务通过它的借用写入了值");
});
export(main);
```

### 借用的 Future 上的超时与 select

`timeout(fut, d, io)` 和二路 `select(a, b, io)` 接收的是 Future 而不是句柄
（对应 Tokio 的 `time::timeout` 和 `select!`）：

- `timeout` 的结果是 `Ok(v)`；截止时间先到时是 `Err(TimeoutError.Elapsed)`；操作数自己被中止时是
  `Err(TimeoutError.Aborted)`；
- `select` 的结果是最先**完成**的操作数，`Some(Selected.First(a))` 或 `Some(Selected.Second(b))`；
  两者都被中止时是 `None`。查看时两者都已完成的话，第一个获胜。

每个操作数都是一个 `Future(T, Io)`，作为一个**有作用域的子任务**运行。失败者以及超过截止时间的操作数会被中止，并且每个操作数都会在组合器
解析之前被 join。如果等待组合器的任务先被中止，中止会中止各个操作数，并且直到每个操作数都停止才算结束；先被丢弃的组合器 Future 同样会中止它们。被中止的任务
永远不会再恢复，而且它的 join 要等到它挂起所在的操作结束后才返回，所以操作数可以是借用的
Future：它的借用随调用结束。

```yo
{ assert } :: import("std/assert");
{ timeout, select, Selected } :: import("std/async");
{ Duration } :: import("std/time/duration");
{ sleep } :: import("std/sys/timer");

Counter :: struct(n : i32);
bump_after :: (fn(c : &mut Counter, ms : u64, io : Io) -> Impl(Future(i32, Io)))(
  io.async({ c : &mut c.*, ms }(io : Io) => {
    io.await(sleep(ms, io), io);
    c.n = (c.n + i32(1));
    c.n
  })
);

main :: (fn(io : Io) -> unit)({
  mut(a) := Counter(n : i32(0));
  mut(b) := Counter(n : i32(10));
  r := io.await(timeout(bump_after(&mut a, u64(500), io), Duration.from_millis(i64(5)), io), io);
  assert(r.is_err(), "截止时间先到；操作数被中止并被 join");
  s := io.await(select(bump_after(&mut a, u64(500), io), bump_after(&mut b, u64(1), io), io), io);
  assert(match(s, .Some(.Second(v)) => (v == i32(11)), _ => false), "更快的操作数获胜");
  assert(a.n == i32(0), "被中止的操作数都没有通过借用写入");
});
export(main);
```

组合器的 Future 于是借用它的操作数所借用的东西，A2 的规则同样适用于它：在创建处被 await，
不能绑定、存储或 spawn，并且它的 `io.await` 的效应包必须是一个位置。同一调用的两个操作数在
任一方是 `&mut` 时不能借出重叠的位置（E0910）：`select(s.next(io), s.next(io), io)`
是错误，而对同一位置的两个 `&` 借用没有问题。

这条规则是结构性的：任何按值参数和结果都是 Future 的函数都在该参数处接受借用的 Future，并且
像所有泛型一样按实例检查，所以它的函数体只能 await 这个操作数，或者把它捕获进自己返回的
Future。结果不是 Future 的函数的按值 Future 参数仍然拒绝借用的 Future（E0909）。

`timeout` 和 `select` 用 `unsafe(io.spawn(fut, io))` 启动它们的操作数。在安全代码中 spawn
借用的 Future 是 E0909，因为任务可能比借用活得更久。在声明了 `pragma(Pragma.AllowUnsafe)`
的文件中，`unsafe(...)` 区域内的 `io.spawn` 接受借用的 Future：由代码保证任务在借用结束之前
结束，`std/async` 的有作用域子任务就是这样做的：在每条路径上 abort 并 join 该任务，并在组合器
自己的 Future 被丢弃时 abort 它。

## 事件循环

异步运行时使用简单的**单线程事件循环**：

```
┌─────────────────────────────────────────────┐
│              事件循环（主线程）               │
│                                             │
│  ┌─────────────────────────────────────┐    │
│  │             就绪队列                │    │
│  │  ┌─────┐ ┌─────┐ ┌─────┐           │    │
│  │  │任务1│ │任务2│ │任务3│  ...      │    │
│  │  └─────┘ └─────┘ └─────┘           │    │
│  └─────────────────────────────────────┘    │
│                    │                        │
│                    ▼                        │
│  ┌─────────────────────────────────────┐    │
│  │         轮询下一个就绪任务            │    │
│  │   - 运行直到 await                  │    │
│  │   - 若 Io 待处理，注册唤醒器         │    │
│  │   - 若已就绪，继续执行               │    │
│  └─────────────────────────────────────┘    │
│                    │                        │
│                    ▼                        │
│  ┌─────────────────────────────────────┐    │
│  │          Io 完成检查                │    │
│  │   - 检查 epoll/kqueue/IOCP          │    │
│  │   - 唤醒已完成的任务                 │    │
│  │   - 加入就绪队列                    │    │
│  └─────────────────────────────────────┘    │
│                                             │
└─────────────────────────────────────────────┘
```

### 事件循环步骤

1. 从就绪队列中**出队**一个就绪任务
2. **轮询**该任务的状态机
3. **若 await 的 Io 未完成**：注册唤醒器，任务休眠
4. **若 await 的 Future 已就绪**：继续到下一状态
5. **若已完成**：将 Future 标记为就绪，唤醒等待者
6. **检查 Io**：向操作系统查询已完成的 Io 事件
7. **唤醒任务**：将被唤醒的任务移入就绪队列
8. **重复**直到所有任务完成

### 线程局部事件循环

每个操作系统线程有自己的事件循环。所有异步运行时状态都是线程局部的（POSIX 上为 `_Thread_local`，Windows 上为 `__declspec(thread)`）：

```c
// 每线程任务队列
static _Thread_local __yo_async_task_queue_t __yo_thread_async_queue = {NULL, NULL, 0};

// 每线程事件循环状态
static _Thread_local bool __yo_async_scheduler_initialized = false;
static _Thread_local bool __yo_io_initialized = false;
static _Thread_local size_t __yo_pending_io_count = 0;
static _Thread_local size_t __yo_active_watch_count = 0;

// 每线程 I/O 后端（以 Linux 为例）
static _Thread_local struct __yo_uring __yo_io_ring;
```

这意味着：

- **主线程**：拥有自己的事件循环，用于 `io.async`/`io.await` 任务
- **工作线程**（来自 `Thread(T).spawn`）：各自获得独立的事件循环
- **同一线程上的多个 Worker**：同一操作系统线程上的 Worker 协作共享该线程的事件循环
- **无跨线程任务迁移**：任务始终在创建它的线程上运行
- **无需加锁**：队列操作在设计上是单线程的
- **进程全局状态**（信号处理器、WSA 初始化、TTY 设置）保持 `static`——所有线程共享

### 运行时初始化

异步运行时是条件生成的——**仅在程序使用 async/await 时**才生成：

- 编译器在代码生成阶段扫描 `io.async`、`io.await` 和 `io.spawn` 调用
- 若无异步代码，运行时（调度器、I/O 子系统、续体队列）**完全不会生成**，`main()` 直接调用用户函数
- 若有异步代码，`main()` 初始化调度器并等待所有任务完成：

```c
int main(int argc, char** argv) {
  __yo_async_scheduler_init();   // 轻量级：仅设置一个标志
  __yo_user_main();
  __yo_async_wait_all();         // 排空队列；若队列为空则立即返回
  return 0;
}
```

**I/O 初始化是惰性的**：`__yo_io_init()` 在首次实际 I/O 操作（文件打开、socket 连接等）时才被调用，而非程序启动时。这意味着仅使用 `yield_now()` 和纯计算的程序不会产生任何 I/O 初始化开销。

类似地，**并行运行时**（线程池、Worker 创建、硬件检测）仅在程序使用 `Thread(T).spawn` 或 `std/thread` 的 `ThreadPool` 时才生成。非并行程序可节省约 450 行生成的 C 代码。

**同步系统辅助函数**（stat/dirent 访问器、sendfile/copyfile、同步文件操作、mmap/madvise、fcntl、flock、socket 地址辅助函数、信号处理器、TTY）始终通过 `generateSysRuntime()` 生成，其中包括跨平台辅助函数和平台特定的同步辅助函数（`generatePlatformSysRuntime{MacOS,Linux,Windows}`）。这些**不依赖 IoFuture**。所有函数均为 `static`，因此未使用的函数会被 C 编译器的死代码消除机制剥离。这确保了使用信号、stat、mmap、TTY 等功能的非异步程序在编译时不会引入完整的异步运行时。

### 平台特定的 I/O 后端

| 平台    | 后端                                            | 文件                    |
| ------- | ----------------------------------------------- | ----------------------- |
| Linux   | `io_uring`（内嵌环形层），epoll 回退              | `src/codegen/async/runtime-io-linux.yo`   |
| macOS   | `kqueue`（kevent 就绪通知 + 同步 pread/pwrite） | `src/codegen/async/runtime-io-macos.yo`   |
| Windows | I/O 完成端口（IOCP）                            | `src/codegen/async/runtime-io-windows.yo` |
| WASM    | POSIX I/O（NODERAWFS）+ 定时器队列              | `src/codegen/async/runtime-io-wasm.yo`    |

#### WASM 异步支持

WASM 目标（通过 emcc 的 `wasm32-unknown-emscripten`）支持核心异步调度器和真正的定时器支持——`io.async()`、`io.await()`、`io.spawn()`、`JoinHandle.await()` 和 `sleep()`（来自 `std/sys/timer`）均可正常工作。调度器使用 NODERAWFS 的 POSIX I/O 进行文件操作，使用排序定时器队列实现非阻塞 sleep。

WASM 上可用的功能：

- `io.async()` — 创建惰性 Future
- `io.await()` — 等待 Future
- `io.spawn()` / `JoinHandle.await()` — 创建并等待任务
- `yield_now()` — 任务间的协作式让出
- 异步中的处理器（`ctl`、`unwind`）
- `sleep()`（来自 `std/sys/timer`）— 通过排序定时器队列实现基于定时器的延迟
- 文件 I/O（`File.open`、`read`、`write`，来自 `std/fs/file` 和 `std/sys/file`）— 通过 NODERAWFS（Node.js）或 Emscripten FS

WASM 上不可用的功能：

- DNS、TCP、UDP — Emscripten 中无网络栈
- 进程创建、信号、文件系统事件 — 无操作系统级 API
- 并行（`Thread(T).spawn`）— 需要 pthread 支持（实验性）

并发辅助函数返回合理的默认值：`__yo_thread_get_hardware_threads()` 返回 1，`__yo_get_thread_id()` 返回 0，`__yo_thread_yield()` 为空操作。

## 内存管理

### 非原子引用计数

由于所有异步代码在同一线程上运行：

- 引用计数无需原子操作
- 简单的递增/递减
- 无同步开销

```c
// 非原子引用计数（单线程）
struct __yo_ref_header {
  size_t ref_count;  // 普通 size_t，不是原子类型！
};

// 递增——无需原子操作！
static inline void yo_rc_inc(__yo_ref_header_t* header) {
  header->ref_count++;
}

// 递减——无需原子操作！
static inline bool yo_rc_dec(__yo_ref_header_t* header) {
  return --header->ref_count == 0;
}
```

### Future 的生命周期管理

Future（异步块状态机）使用**引用计数**来处理任务在被 await 之前就完成的情况：

**生命周期模式："事件循环持有引用"**

```yo
main :: (fn(io : Io) -> unit)({
  task := io.async((io : Io) => .{
    /* 工作 */
  });
  // task 为冷状态（refcount=1），尚未启动
  h := io.spawn(task, io);
  // spawn 消耗 `task`：它的引用移入 JoinHandle，运行中的任务（事件循环）
  // 再 +1（refcount=2）
  _r := h.await(io);
  // 等待完成，读出结果
  // 任务完成，事件循环释放引用（refcount=1）
  // h 离开作用域（refcount=0，被释放）
});
export(main);
```

**引用计数生命周期：**

1. **创建**：`io.async(fn)` 分配状态机，`refcount = 1`
2. **启动（通过 await/spawn）**：Future 被消耗，调用方的引用移入 await（或
   `JoinHandle`），`__yo_incr_rc()` 再为运行中的任务加一（refcount = 2）
3. **await 结束**：await 移出结果并释放它的引用（refcount = 1）；句柄被丢弃时
   释放它的引用
4. **任务完成**：状态机调用 `__yo_decr_rc()`（refcount = 0，被释放）

**核心洞察**：即使用户代码提前丢弃句柄，任务也会保持存活直到完成！

**`JoinHandle(T)` 持有一个引用。** `io.spawn` 返回一个只可移动的值结构体，它持有
任务 Future 的一个引用：`io.spawn` 消耗了 Future，它的引用移入句柄。句柄没有 `Clone`，
因此一个任务只有一个句柄。await 它（`h.await(io)`，或 `io.await(h.join(io), io)`）会
消耗它：结果从任务中移出，句柄的引用被释放。一个未被 await 就被丢弃的句柄会**分离**
任务：它的 `Drop` 释放引用，任务继续运行，并在结束时释放自己，因此一句即发即弃的
`io.spawn(task, io);` 不会泄漏任何东西。

**线程的程序体返回时仍处于 pending 或排队状态的任务，会在该线程退出时被 abort 并
释放。** 之后不会再有任何东西驱动这个线程的事件循环，因此运行时会 abort 所有仍排队、
或仍停靠在定时器 / I/O 操作上的任务，并释放任务本身、它等待中的 future 以及它捕获的
全部内容——任务的 `Drop` 实现会在那里运行。`main` 返回之后不会再有任何任务体被
恢复执行：被 abort 任务的 resume 只运行它的释放守卫。

**实现细节：**

状态机结构体的第一个字段是 `__yo_ref_header_t`：

```c
struct async_block_state_t {
  __yo_ref_header_t header;  // 必须是第一个字段，以使 __yo_decr_rc 正常工作
  int state;
  // ... 其他字段 ...
};
```

`Impl(Future(T))` 类型使用 `__yo_sometype_drop`，它调用 `__yo_decr_rc`：

```c
void yo_id_12345(async_block_state_t* self) {  // future 的 drop
  if (self != NULL) { __yo_decr_rc((void*)self); };
}
```

### 状态机生命周期

```c
// 1. 创建——分配带状态机的 Future（冷，refcount=1）
FunctionName_Future* future = __yo_malloc(sizeof(FunctionName_Future));
future->header.ref_count = 1;
future->state = 0;  // 冷——尚未启动
// 初始化状态机字段...

// 2. 启动（惰性）——由 io.await 或 io.spawn 触发
__yo_incr_rc(future);  // refcount = 2
future->__yo_resume_fn(future);  // 运行到首次 yield/await
// 任务在 yield 处挂起，被加入事件循环队列

// 3. 事件循环——运行就绪任务
while (not_complete) {
  __yo_async_run_ready_tasks();  // 恢复排队的任务
}

// 4. 完成
future->state = -1;  // 标记为已完成
future->result = final_value;
__yo_decr_rc(future);  // 释放运行中任务的引用
// 唤醒续体（如果有的话）

// 5. 清理——当用户释放时，refcount 达到 0，被释放
```

### `Impl(Future(T))` 的分派与分配模型

**`Impl(Future(T))` 是静态分派。其值是捕获的值；状态机是使用非原子引用计数的堆单元，在 future 启动时分配。**

每个 `io.async` 块都是它自己的具体 future 类型。按值接收 future 的函数
`fn(f : Impl(Future(T, E)), ...)` 会针对调用它时传入的每种 future 类型各特化一份，就像接收
`Impl(Fn(...))` 的函数针对每个闭包特化一样：用两个不同的 future 调用它会生成两份副本，用同一个
future 再次调用则复用其中一份。

1. **值与单元**：`io.async(fn)` 像闭包一样按值返回闭包的捕获，不分配任何内存。对该 future 的第一次
   `io.await` 或 `io.spawn` 把捕获交给块的构造函数，构造函数（从按类型划分的池中）分配状态机并把捕获移入。
   启动前就被丢弃的 future 只丢弃它的捕获，从不分配。`BoxFuture(T)` 由 `BoxFuture.new` 在未启动时
   分配，它的 await 或 spawn 在这个块中启动它。单元放在堆上，因为：

   - Future 跨 C 栈帧挂起和恢复——状态机必须比创建它的栈帧存活更久
   - 事件循环将续体排入队列，形式为 `(resume_fn, state_machine_ptr)` 对——需要稳定的地址
   - 可以同时存在多个引用（用户代码 + 事件循环）

2. **引用计数**：每个状态机的第一个字段是 `__yo_ref_header_t`。引用计数是非原子的，因为所有异步代码运行在单线程上。典型的生命周期为：

   - 启动（await/spawn）：构造函数创建单元，`refcount = 1`，由 await 方（它的 await 槽）或 `JoinHandle` 持有
   - 任务运行期间，事件循环持有自己的一个引用，任务结束时释放
   - 持有者释放后 `refcount = 0`：dispose 函数运行，单元被释放

3. **C 表示**：在生成的 C 代码中，`io.async` 的 future 编译为保存其捕获的结构体（`<block>_fut_t`），已启动的任务编译为 `state_machine_struct*`。Yo 类型系统将两者都视为不透明的——用户代码无法检查结构体字段。

4. **Dispose 函数**：每个状态机类型都有一个自定义的 dispose 函数：

   - 丢弃捕获结构体（外部作用域变量）
   - 丢弃结果值（如果已完成且结果包含引用计数类型）
   - 丢弃局部变量（如果在执行中途被中止）
   - 内存由 `__yo_decr_rc` 在 dispose 函数返回后释放

5. **sync_fut_t 优化**：当异步块**没有 await 点**（纯同步）时，生成轻量级的 `sync_fut_t` 结构体而非完整的状态机。它具有相同的头部布局但没有状态分派——resume 函数仅调用闭包并将状态设为 -1（已完成）。

6. **被 await 的子 future 运行在父状态机的帧里**：当一个状态机 await 一个 `io.async` future，且该
   future 的类型在 await 处已知（是该块自己的值，而不是被擦除的槽位）、其函数体的效果行恰好是 `Io`、
   并且它不会再次到达正在 await 的块（没有经由该 await 的递归）时，子 future 不分配单元。它的帧（捕获、
   `Io`、跨 await 的局部变量）直接建在父状态机的 await 槽中——这是父状态机所有 await 共用的一个
   union——父状态机的 step 直接调用子 future 的 step。没有 await 的子 future 在父 step 的 C 局部变量中
   运行。中止父任务时，子帧的局部变量与父任务的一起被 drop。效果行不止 `Io` 的 future（指名了某个
   handler 类型）仍拥有自己的单元，装箱的 future（`BoxFuture`，每个递归都是）拥有自己的块。编译时设置
   `YO_ASYNC_EMBED=0` 可关闭这种内嵌。`yo compile --max-frame-size N` 在任一帧（单元的帧或内嵌的帧）
   大于 `N` 字节时让 C 编译失败，并指出该块的源码行。

**为什么不用栈分配？** 已启动任务的单元比启动它的栈帧存活更久：它会挂起，之后由事件循环恢复。启动前的 future 值就是它的捕获，可以像任何值一样移动，所以在函数 `f()` 中创建的 Future 可以在 `f()` 返回后才在函数 `g()` 中被 await。唯一的例外是在 `io.async` 之外（`main` 或普通函数中）对效果行恰好为 `Io` 的 `io.async` future 执行的 `io.await`：该 await 要等任务结束才返回，因此单元直接放在发起 await 的函数的 C 栈帧中，并在 await 结束时被 dispose。

### 状态机内存

一个任务就是一次堆分配：

- 40 字节的头部：引用计数、状态、指向该类型操作表的指针（resume、效果绑定、中止钩子），以及第一个等待者；
- 结果；
- 捕获的值与闭包参数（一个 `Io` 占 32 字节）；
- 一个指针，指向任务当前挂起等待的 future；
- 每个跨越 `await` 仍然存活的局部变量占一个字段。

只在两个 await 之间使用的局部变量仍是 C resume 函数的局部变量，不占任务的空间。存活区间互不重叠、C 类型相同的局部变量共用一个字段，持有堆内存的值也不例外。在 x86_64 上实测：一个 await、捕获很少的任务为 88 字节；十六个顺序 await、结果全部在最后才相加的任务为 152 字节，其中 60 字节是尚待相加的十五个结果。

`io.spawn(future, e, alloc : .Some(a))` 改从分配器 `a` 取任务块，与 `Box.new(v, alloc : .Some(a))` 相同，任务释放时把块还给 `a`。默认是 `alloc : .None`。这个参数只放置冷的 `io.async` future：box 的块在 spawn 之前就已存在，所以对 box 带 `alloc` 调用 `io.spawn` 是错误。

## 性能特征

### 内存使用

**10,000 个并发异步操作：**

- 状态机：10,000 × 约 100 字节 = 1MB
- 无需线程栈！

**对比：**

- 10,000 个操作系统线程 × 1MB 栈 = 10GB ❌
- 10,000 个 Go goroutine × 2KB = 20MB
- 10,000 个 Yo 异步任务 × 约 100 字节 = 1MB ✅

### 吞吐量

在一台负载较高的 32 线程 x86_64 机器上测得（`--optimize 2`，10 万次操作的每次耗时中位数，
误差按 ±2× 看待）：

| 操作 | ns |
|---|---|
| `io.await` 一个已完成的 future | ~4 |
| 同步完成的冷启动子 future | ~25 |
| 同上，同时有其他 I/O 停在内核中 | ~24 |
| 4 层嵌套 await 的链 | ~150 |
| 对一个不含 await 的任务 `io.spawn` + `JoinHandle.await` | ~210 |

同步完成的子 future 会就地继续执行（每次恢复的预算为 1024），而结束的任务会把同一个
调度步骤的剩余部分交给它的等待方，因此两者都不必经过运行队列或内核。

- 无上下文切换（同一线程）
- 无同步开销
- 缓存友好（小型状态机）

## 异步迭代：`Stream` trait

`Iterator` 现在就产出值，`Future` 稍后产出一个值。**`Stream`** 兼具两者 ——
“稍后产出一个值，而且反复产出”：

```yo
Stream :: trait(
  Item : Type,
  next : (fn(self : &mut Self, io : Io) -> Impl(Future(Option(Self.Item), Io)))
);
```

它位于 `std/async/stream`，`.None` 表示流已结束 —— 这是终止状态，并且会一直保持
终止。

```yo
{ Stream } :: import("std/async/stream");
{ TcpListener } :: import("std/net/tcp");

conns := listener.incoming().take(usize(3)); // 惰性的 Stream
accepted := io.await(conns.collect(io), io); // ArrayList(Result(TcpStream, IoError))
```

### 谁实现了它

| 类型 | 它的流 |
| --- | --- |
| `TcpListener.incoming()`（`std/net/tcp`） | `Item = Result(TcpStream, IoError)` —— 每一项是一条连接 |
| `Watcher`（`std/fs/watch`） | `Item = FsEvent` —— watcher 关闭且队列排空后为 `.None` |
| `Channel(T)`（`std/async/channel`） | `Item = T` —— `next` 就是 `recv`；关闭且排空后为 `.None` |

### 组合器与消费者

它们只写一次，定义在 `where(S <: Stream)` 上，与 `Iterator` 的组合器一一对应。
每个组合器都按值接收流和它的闭包：适配器是一个普通的值，拥有它所包装的东西。
消费者同样按值接收流，因此它们返回的 future 拥有这个流，任务也就可以拥有这个
future（`io.spawn(chain.collect(io), io)`）。

| 惰性组合器 | 作用 |
| --- | --- |
| `map(f)` | 变换每一项 |
| `filter(pred)` | 只保留满足 `pred` 的项（按值传入，与 `map` 对称） |
| `filter_map(f)` | `f` 返回 `Option(B)`，只产出其中的 `.Some` |
| `take(n)` | 最多产出 `n` 项后结束，之后不再触碰上游 |
| `skip(n)` | 丢弃前 `n` 项 |

| 消费者 | 作用 |
| --- | --- |
| `for_each(f, io)` | 驱动流直到结束，对每一项调用 `f` |
| `collect(io)` | 驱动流直到结束，把所有项收集进 `ArrayList` |

对流的循环直接写出来 —— `while` + `io.await(s.next(io), io)` + `match` —— 因此
循环体里可以使用 `break`、`continue` 和 `return`：

```yo
// 最多取五个“内容变更”事件的名字。
names := watcher.filter(e => (e.kind == FsEventKind.Change)).map(e => e.name).take(usize(5));
io.await(names.for_each(n => println(&n), io), io);

// 或者对一条同样构造的链写成可以提前结束的循环：这里遇到第一个空名字就停。
mut(s) := names2;
while(true, {
  nx := io.await(s.next(io), io);
  match(
    nx,
    .Some(n) => {
      if(n.len() == usize(0), {
        break;
      });
      println(&n);
    },
    .None => {
      break;
    }
  );
});
```

### 如何实现一个流

`next` 的接收者是 `self : &mut Self`，和 `Iterator` 一样，它返回的 future 借用这个流：
函数体在捕获列表里写明这个借用（`{ &mut self }`），因此 future 是二等的。它在创建的
地方被 await（`io.await(s.next(io), io)`），或者从一个它所借用的 `&mut` 参数所属的
函数中返回，但不能被存储或 spawn。因此流的源头是一个普通的值，`next` 通过借用写入
它的字段：

```yo
Countdown :: struct(_n : i32);
impl(
  Countdown,
  Stream(
    Item : i32,
    next : (fn(self : &mut Self, io : Io) -> Impl(Future(Option(i32), Io)))(
      io.async({ &mut self }(io : Io) =>
        cond(
          (self._n <= i32(0)) => Option(i32).None,
          true => {
            v := self._n;
            self._n = (self._n - i32(1));
            Option(i32).Some(v)
          }
        ))
    )
  )
);
```

如果流的项**可能失败**，就把失败装进项里 —— `Item = Result(T, E)`，正如
`incoming` 产出 `Result(TcpStream, IoError)`。这也是 `next` 的 future 是
`Future(_, Io)` 而不是 `Future(_, IoExn)` 的原因：**流从不抛异常**，所以单项失败
不会结束整个序列，消费者也不需要 `Exception` 处理器。

### 动手前需要知道的四件事

1. **组合链要在 `io.async` 体的外面构造。** 在 async 体内部把闭包传给泛型回调
   参数，会让外层 future 的结果类型无法确定，而错误会报在调用方的 `await` 上。
   先构造链，再在任意位置 await 它 —— 包括在 spawn 出去的任务里：

   ```yo
   chain := source.map(x => f(x)); // 在外面构造
   task := io.async({ chain }(io : Io) => io.await(chain.collect(io), io)); // 在里面 await
   ```

2. **循环直接写在任务体里。** 其中的 `io.await` 和其他 await 一样会挂起所在的
   任务，所以在 spawn 出去的任务里和在 `main` 里都能用。挂起点是写在 `io.async`
   体里的 `io.await`；任务所调用的函数内部的 `io.await` 会阻塞，而不是挂起，因此
   std 不提供把 await 藏在名字后面的循环形式：

   ```yo
   mut(s) := stream;
   while(true, {
     nx := io.await(s.next(io), io);
     match(
       nx,
       .Some(x) => .{ … },
       .None => {
         break;
       }
     );
   });
   ```

3. **泛型消费者就是普通的泛型函数。** `where(S <: Stream)`、
   `where(S <: Stream(Item := i32))` 以及带泛型 `A` 的 `where(S <: Stream(Item := A))`
   都能接受流的源头和组合链。泛型 `A` 会从实参的 `Stream` impl 中绑定，函数体可以使用它
   （`ArrayList(A)`、`A <: Add(A)`），也可以在该参数上调用 blanket 组合子
   （`s.collect(io)`、`s.map(f)`）。

4. **`.None` 是终止状态。** 消费者据此停止，所以实现者结束之后必须继续回答
   `.None`，绝不能“结束后又恢复”。

## API

### 核心操作

```yo
{ yield_now } :: import("std/async/waker");

// io.async：创建惰性 Future（冷，在 await/spawn 之前不会启动）
task := io.async((io : Io) => {
  // 函数体
  return(value);
});

// io.await：若为冷任务则启动，等待完成，返回结果
result := io.await(task, io);

// io.spawn：启动冷 Future 但不等待，返回 JoinHandle(T)
handle1 := io.spawn(task1, io);
handle2 := io.spawn(task2, io);
// spawn 后任务正在运行——handle.await 返回 Option(T)
r1 := handle1.await(io);
r2 := handle2.await(io);
```

### 示例：使用 Spawn 的并发任务

```yo
{ yield_now } :: import("std/async/waker");
{ RefCell } :: import("std/sync/refcell");

main :: (fn(io : Io) -> unit)({
  counter := Rc.new(RefCell(i32).new(i32(0)));

  task1 := io.async({ counter : Rc.clone(counter) }(io : Io) => {
    counter.*.replace_with(v => (v.* + i32(1)));
    io.await(yield_now(io), io);
    counter.*.replace_with(v => (v.* + i32(1)));
    return(counter.*.with(v => v.*));
  });

  task2 := io.async({ counter : Rc.clone(counter) }(io : Io) => {
    counter.*.replace_with(v => (v.* + i32(10)));
    io.await(yield_now(io), io);
    counter.*.replace_with(v => (v.* + i32(10)));
    return(counter.*.with(v => v.*));
  });

  // 任务为冷状态——counter 仍为 0
  handle1 := io.spawn(task1, io);
  handle2 := io.spawn(task2, io);
  // 两者通过交替执行运行：counter = 22
  result1 := handle1.await(io);
  result2 := handle2.await(io);
});
export(main);
```

### 示例：顺序 Await（不使用 Spawn）

```yo
{ yield_now } :: import("std/async/waker");
{ RefCell } :: import("std/sync/refcell");

main :: (fn(io : Io) -> unit)({
  counter := Rc.new(RefCell(i32).new(i32(0)));

  task1 := io.async({ counter : Rc.clone(counter) }(io : Io) => {
    counter.*.replace_with(v => (v.* + i32(1)));
    io.await(yield_now(io), io);
    counter.*.replace_with(v => (v.* + i32(1)));
  });

  task2 := io.async({ counter : Rc.clone(counter) }(io : Io) => {
    counter.*.replace_with(v => (v.* + i32(10)));
    io.await(yield_now(io), io);
    counter.*.replace_with(v => (v.* + i32(10)));
  });

  // 不使用 spawn：任务顺序执行
  io.await(task1, io); // task1 完整运行至完成
  io.await(task2, io); // 然后 task2 完整运行至完成
  // counter 无论哪种方式都等于 22，但没有交替执行
});
export(main);
```

### 从另一个任务唤醒任务：`Waker` 与 `Park`

`yield_now` 把一个轮次交还给事件循环，但它无法让一个任务等待**另一个任务的进展**。
那需要一个可以被对方触发的令牌，`std/async/waker` 就是它。

```yo
{ Park } :: import("std/async/waker");

// 等待方。先创建 park，把它的 waker 交给将来发信号的一方，然后挂起 ——
// 顺序就是这样，中间不能有 await。
p := Park.new(io);
waiters.push(p.waker());
io.await(p.wait(io), io);

// 发信号方，可以来自任何其他任务：
match(waiters.pop(), .Some(w) => w.wake(), .None => ());
```

`Waker` 是只能移动的值：被 push 之后，上面的等待列表就拥有它，`pop` 再把它移出来，
丢弃它会释放它的令牌。`Park` 也只能移动，`wait` 会消耗它。`Mutex` 和 `Channel` 就是这样
维护它们的等待列表的。

有三条性质值得记住，因为建立在它之上的原语都依赖它们：

- **在等待方挂起之前到达的唤醒不会丢失。** await 点会先读取 future 的状态，
  再注册续延，所以一个已被唤醒的 park 会直接就地恢复，而不会挂起。
- **唤醒是幂等的。** 第二次 `wake()`，或者唤醒一个任务已经结束的 park，都是空操作。
  因此等待者列表可以逐个唤醒所有人，而无需记录谁已经跑过了。
- **被取消的等待者会告诉你。** 如果被 park 的任务已被取消、永远不会运行，
  那么刚调用完 `w.wake()` 后 `w.is_woken()` 为 `false`。等待者列表据此把唤醒转交
  给下一个等待者，`Mutex` 和 `Channel` 正是靠这一点在 `abort` 和 `timeout` 下保持正确。
- **无人能唤醒的 park 会被报告，而不是挂死。** 运行时会统计存活的 waker 令牌；
  当没有可运行的任务、没有未完成的 I/O，却仍有令牌存活时，事件循环会明确报告并停止，
  而不是空转。

对于只需要一个 waker 的常见情形，`park(register, io)` 把整个顺序包好了：

```yo
{ park } :: import("std/async/waker");

io.await(
  park((w : Waker) => {
    slot.* = Option(Waker).Some(w);
  }, io),
  io
);
```

`register` 在挂起**之前**运行并拿到 waker，所以顺序不可能写错。这与 Rust 的
`Future::poll(cx)` 是同一种形状。当等待者列表需要自己持有令牌时，直接使用 `Park`。

### 在任务之间共享锁：异步 `Mutex`

`std/async/mutex` 的 `Mutex(T)` 是一把临界区可以跨越 await 的锁：发现锁被占用的任务会停放自己，`unlock` 把锁移交给等待最久的任务。它与 Rust 的 `tokio::sync::Mutex` 一致：

- `Mutex` 是只能移动的值（复制它是 E0901），任务以 `Arc(Mutex(T))` 共享它，每个任务持有 `Arc` 上自己的句柄；
- `lock(self : &Self, io)` 和 `with_lock` 返回借用该互斥锁的 Future，所以它要在创建处通过句柄等待：`io.await(m.*.lock(io), io)`（经由 `Arc` 的共享借用可以跨越挂起点，见上文“借用的 Future”）；
- 当 `T` 是 `Send` 时它是 `Send` 和 `Sync`：一个短暂的阻塞守卫保护它的状态，所以不同线程的事件循环上的任务也可以争用同一把锁。`with_lock` 的函数体运行时从不持有这个守卫；
- 等待者按到达顺序获得锁，无论各自运行在哪个线程的事件循环上：`unlock` 让锁保持占用，并把它标记为队首等待者所有，所以后来者和 `try_lock` 都无法抢先拿走它。

```yo
{ assert } :: import("std/assert");
{ Mutex } :: import("std/async/mutex");
{ sleep } :: import("std/sys/timer");

main :: (fn(io : Io) -> unit)({
  m := Arc.new(Mutex(i64).new(i64(0)));
  worker := Arc.clone(m); // 同一把锁的另一个句柄
  h := io.spawn(
    io.async({ worker }(io : Io) => {
      io.await(worker.*.lock(io), io);
      before := worker.*.get();
      io.await(sleep(u64(1), io), io); // 临界区跨越 await 仍然互斥
      worker.*.set(before + i64(1));
      worker.*.unlock();
    }),
    io
  );
  io.await(m.*.lock(io), io);
  m.*.set(m.*.get() + i64(1));
  m.*.unlock();
  h.await(io);
  assert(m.*.get() == i64(2), "both sections ran under the lock");
});
export(main);
```

单线程共享方式 `Rc(Mutex(T))`（Rust 的 `Rc<Mutex<T>>`）同样可用：`Rc` 的载荷经由句柄是只读的，所以 `r : Rc(Mutex(T))` 时 `io.await(r.*.lock(io), io)` 是允许的。

### `yield_now`：不带定时器的公平让出

`std/async/waker` 的 `yield_now` 是唯一的协作式让出：
它的 future 创建时处于 pending 状态，由下一次就绪任务批处理在测量完自己的配额
之后完成它，于是被恢复的任务在下一个轮次运行，中间正好有一次 I/O 轮询。它
之下没有定时器。

## 与其他语言的比较

| 语言                     | 模型           | 线程模型   | 每任务内存 | 最大并发数 |
| ------------------------ | -------------- | ---------- | ---------- | ---------- |
| **Yo**                   | 无栈状态机     | **单线程** | ~200 字节  | 百万级     |
| **JavaScript**           | 无栈 Promise   | **单线程** | ~100 字节  | 百万级     |
| **Python (asyncio)**     | 无栈协程       | **单线程** | ~200 字节  | 百万级     |
| **Rust（单线程执行器）** | 无栈 Future    | **单线程** | ~100 字节  | 百万级     |
| **Rust（tokio 多线程）** | 无栈 Future    | 多线程     | ~100 字节  | 百万级     |
| **Go**                   | 有栈 goroutine | 多线程     | 2KB+       | 10万-100万 |

**注意**：Yo 的单线程异步模型与 JavaScript 和 Python asyncio 最为相似：

- ✅ 简单的心智模型（无线程安全问题）
- ✅ 不需要 Send/Sync trait
- ✅ 无原子引用计数开销
- ✅ Web 开发者熟悉

如需并行，请使用 `Thread(T).spawn`（参见 `PARALLELISM.md`）。

## 效应注入（运行时效应绑定）

当异步闭包通过 `e : E` 声明效应参数时，处理器在 `io.async` 创建时可能尚未确定。Yo 支持**运行时效应注入**：调用方在 `io.spawn` 或 `io.await` 时提供具体的处理器，将其绑定到 Future 的捕获结构体中。`io.spawn` 返回 `JoinHandle(T)`，可通过 `handle.await(io)` 等待并返回 `Option(T)`。

### 何时使用运行时注入？

当以下条件**全部**满足时，效应参数在捕获结构体中成为运行时 `void*` 字段：

1. 参数是**函数类型**（不是像 `Io` 这样的模块）
2. 函数类型**没有 `generic` 参数**（像 `fn(generic(T : Type), ...) -> T` 这样的泛型效应在编译期解析）
3. 处理器在 `io.async` 创建时**尚未解析**（外部作用域中没有 `(name : Type) = handler` 绑定）

如果处理器在创建时已可用（通过 `given` 绑定），则在编译期解析，参数保持为编译期专用。

### 一次性设置语义

效应注入遵循**一次性设置**语义。首次将 Future 从 pending（状态 0）转换为 running 的 `io.spawn` 或 `io.await` 调用会绑定效应处理器。后续使用不同 `e : E` 参数的 `io.spawn`/`io.await` 调用不会生效——原始处理器被保留。

```yo
Log :: (fn(msg : String) -> unit);
Ctx :: struct(io : Io, log : Log);

task := io.async((e : Ctx) => {
  e.log(`hello`);
});

(log1 : Log) = (
  msg -> {
    println(`Log1: ${msg}`);
  }
);

// spawn 的效应参数携带 log1；任务启动时它被绑定进 Future 的捕获，
// JoinHandle 会记住它。
handle := io.spawn(task, Ctx(io : io, log : log1));

// handle.await 使用已绑定的处理器
handle.await(io);
// 输出："Log1: hello"
```

### 工作原理（实现）

1. **求值器**：在 `io.async` 时未解析的函数类型 `using` 参数被添加到闭包的 `capturedVariablesWithValues` 中，带有 `isEffectParam: true` 和 `value: undefined`。

2. **捕获结构体**：效应参数字段在 C 中类型为 `void*`，在 Future 创建时初始化为 NULL。

3. **spawn/await 时注入**：当调用 `io.spawn(task, ...)` 或 `io.await(task, ...)` 且 Future 仍为冷状态（state == 0）时，代码生成器会生成如下赋值：

   ```c
   future->__capture.log = (void*)fn_handler;
   ```

4. **通过 void\* 调用**：在异步闭包体内，对效应参数的调用通过函数指针强制转换进行：
   ```c
   ((return_type (*)(param_types...))sm->__capture.log)(args);
   ```

### 编译期 vs 运行时效应

| 条件                                 | 解析方式   | C 表示           |
| ------------------------------------ | ---------- | ---------------- |
| `handler` 在 `io.async` 时在作用域内 | 编译期     | 直接函数调用     |
| 泛型效应（`generic(T)`）             | 编译期     | 直接函数调用     |
| 模块（`Io`）类型                     | 编译期     | 无运行时字段     |
| 非泛型、未解析的处理器               | 运行时注入 | `void*` 捕获字段 |

## Async + 处理器

处理器与 async 协同工作：异步闭包可以通过 `e : E` 声明效应参数，调用方在 `io.await` 或 `io.spawn` 时注入处理器。本节介绍已测试的场景和已知限制。

### 已测试场景

| 场景                                    | 描述                                                 |
| --------------------------------------- | ---------------------------------------------------- |
| 异步闭包内的效应恢复                    | 处理器 `return` 一个值，异步闭包接收该值             |
| 跨多次 yield 的效应恢复                 | 每次 `io.await(yield_now())` 后调用效应                  |
| 通过 `io.await` 注入两个效应            | 两个独立的效应处理器同时注入                         |
| 通过 `io.spawn` 注入两个效应            | 同上，但通过 `io.spawn` + `handle.await`             |
| while 循环中的效应恢复                  | 在带 yield 的 `while` 循环体中调用效应               |
| while 循环中带 break 的效应恢复         | 效应根据返回值触发 `break`                           |
| 注入效应的 unwind 中止 Future           | 处理器调用 `unwind`，Future 进入 `Aborted` 状态      |
| 通过 spawn 注入效应的 JoinHandle unwind | 同上，但使用 `io.spawn`，`handle.await` 返回 `.None` |
| 异步内部的 given 处理器跨 yield         | `given` 绑定在异步体内定义，在 yield 后使用          |

### 已知限制

1. **效应处理器不是闭包** — 处理器函数是独立的 C 函数，无法捕获外部作用域的变量。请通过显式参数或 `Rc` 传递状态。参见 `docs/en-US/ALGEBRAIC_EFFECTS.md`。

本文档早期版本列出的限制——异步中的三参数 `while`、二元表达式作为异步返回值，以及一个从未有过 issue 记录、也无法复现的"异步 unwind 引用计数双重递减"——都已不存在。参见 `issues/fixed/async-while-3arg-form.md` 和 `issues/fixed/async-sm-result-type-binary-expr.md`。

## 总结

Yo 的 async/await 提供：

1. **惰性执行** — `io.async(fn)` 创建冷 Future，在 `io.await` 或 `io.spawn` 之前不会启动；两者都会消耗 Future
2. **单线程并发** — 所有异步代码运行在同一线程上
3. **并发 spawn** — `io.spawn(f)` 启动冷 Future 但不等待，返回 `JoinHandle(T)`
4. **无线程安全顾虑** — 不可能发生数据竞争
5. **显式能力** — 通过 `io : Io` 显式声明 Io 能力
6. **状态机变换** — 零成本抽象
7. **非原子引用计数** — 无同步开销
8. **内存高效** — 数百万并发任务（每个约 200 字节）
9. **公平性** — yield 点确保任务正确交替执行
10. **零成本** — 编译为高效的 C 代码

### 快速参考

```yo
{ yield_now } :: import("std/async/waker");

// 创建惰性异步任务
task := io.async((io : Io) => {
  io.await(yield_now(io), io); // 让出控制权给事件循环
  return(i32(42));
});

// 顺序：启动并运行至完成
result := io.await(task, io);

// 并发：启动任务但不等待，然后 await handle
handle1 := io.spawn(task1, io);
handle2 := io.spawn(task2, io);
r1 := handle1.await(io); // Option(T)
r2 := handle2.await(io); // Option(T)
```

### 核心原则

1. **惰性执行** — `io.async(fn)` 创建冷 Future
2. **`io.await(task)`** — 启动冷任务，顺序运行至完成
3. **`io.spawn(task)`** — 启动冷任务但不等待，返回 `JoinHandle(T)`
4. **`handle.await(io)`** — 等待已 spawn 的任务，返回 `Option(T)`（unwind 时返回 `.None`）
5. **单线程** — 所有异步代码运行在调用线程上
6. **`yield_now()` 让出** — 挂起任务，将控制权交给其他就绪任务
7. **状态机** — 编译器将每个 `io.await` 变换为状态转换
8. **每个事件循环一个线程** — `io.spawn` 不要求 `Send`；`Io` 和 `JoinHandle` 是 `!Send`，任务离不开它的循环
9. **非原子引用计数** — 简单的引用计数（无同步）
10. **事件循环** — 运行就绪任务，检查 Io 完成
11. **零成本** — 编译为高效的 C 代码

### 使用场景

| 使用场景           | 机制                                |
| ------------------ | ----------------------------------- |
| Io 密集型并发任务  | `io.async`/`io.await`               |
| 同时运行多个任务   | `io.spawn` + `handle.await`         |
| CPU 密集型并行计算 | `Thread(T).spawn`（参见 PARALLELISM.md） |
| 后台处理           | `Thread(T).spawn`（参见 PARALLELISM.md） |
| 等待多个 Io        | `io.spawn` + `handle.await`         |
| 消费异步序列       | `Stream` + `for_each`/`collect`（参见[异步迭代](#异步迭代stream-trait)） |
| 利用多个 CPU 核心  | `Thread(T).spawn`（参见 PARALLELISM.md） |

## Linux 上的后端选择（`YO_IO_BACKEND`）

在 Linux 上，运行时在首次异步操作时为每个线程选择一次后端，且不再更改：

1. **io_uring**（内核允许时的默认选择——5.6+，未被封锁）。
2. **epoll 回退**——当无法创建环形队列时自动选择（无 io_uring 的内核，或
   封锁它的沙箱，例如 Docker 的默认 seccomp 配置）。套接字、管道与终端使用
   就绪驱动；普通文件以及 epoll 无法表达的操作在 future 中同步完成，与
   macOS 后端的行为一致。
3. **降级（degraded）**——仅当 epoll 也不可用时：每个异步操作以 errno
   完成，而不是挂起或退出进程。

选择过程从不是静默的：回退会为每个 I/O 线程向 stderr 输出一行日志，写明
errno（遇到 `ENOSYS` 时还会指出可能的原因——例如 Docker 默认配置这样的
seccomp 过滤器）。可通过 `YO_IO_BACKEND` 环境变量固定后端用于测试或基准测试
（`auto`（默认）| `uring` | `epoll`）；固定的后端初始化失败时是硬错误，
而不是静默切换；其他取值同样是错误，因此拼写错误不会悄悄变成 `auto`。

### Linux 上各操作在哪里执行

两个后端都会尽量让操作在事件循环无需等待的情况下完成，因为经过事件循环的一
次往返（挂起任务、进入内核、收割完成事件、恢复任务）远比系统调用本身昂贵：

- **套接字：** `send`/`recv`/`sendto`/`recvfrom` 先以 `MSG_DONTWAIT` 内联尝
  试；只有会阻塞的结果才会让任务挂起（一个 io_uring SQE，或一次 epoll 注册）。
  内联尝试绝不会抢在同一套接字上同方向、仍在排队的更早操作之前。若某套接字上
  一次内联 `recv` 会阻塞，它的下一次 `recv` 直接交给环形队列（或直接交给
  epoll），直到某次接收在事件循环无需等待的情况下完成。
- **定时器：** 在两个后端上，一次 sleep 都是每线程定时器堆中的一个节点；事件循
  环的等待以最早的截止时间为界。设置与取消定时器都不需要系统调用（std/async
  的 `timeout` 会在被保护的工作先完成时取消其截止任务）。
- **io_uring 上的文件元数据：** `stat`、`mkdir`、`unlink`、`rename`、
  `symlink`、`link` 以及会创建或截断文件的 open 在事件循环线程上内联执行。内核
  无法以非阻塞方式完成这些操作，因此 io_uring 总是把它们交给工作线程；这次交接
  实测约 57 µs，而系统调用本身只需 0.3–3 µs。在慢速或网络文件系统上，路径查找
  会在其持续期间阻塞事件循环——这正是 macOS 与 epoll 回退一直以来的约定。缓冲
  写入先以 `RWF_NOWAIT` 内联尝试，仅在内核拒绝时才交给环形队列；在当前内核上
  ext4 与 tmpfs 会拒绝，且该拒绝会按描述符记住。读取、普通 open、`fsync` 与
  `ftruncate` 仍走环形队列。
- **监视（watch）**（`std/sys/events` 的 poll 句柄、`std/fs/watch`）：被监视
  的描述符会结束一次阻塞等待，因此即使有无关 I/O 在进行，回调也会触发；
  `Watcher.next` 会挂起而不是轮询。

### macOS 上各操作在哪里执行

kqueue 后端遵循同样的“不经事件循环就完成”原则，并额外有两条 macOS 特有的
规则：事件循环从不为一次不可能找到任何事件的内核扫描付费，也从不无故唤醒。

- **套接字：** `send`/`recv`/`sendto`/`recvfrom`/`accept` 先内联尝试（带
  `MSG_DONTWAIT`）；只有会阻塞的结果才让任务挂起在该描述符的
  `EVFILT_READ`/`EVFILT_WRITE` knote 上。内联尝试绝不会抢在同一描述符上同方
  向、仍在挂起的更早操作之前。若某套接字上一次内联 `recv` 会阻塞，它的下一次
  `recv` 直接挂起，直到某次接收发现数据其实早已到达。事件送达后的无标志
  `recv` 是一次普通的 `read`：事件报告了可读字节数，因此它不会阻塞。
- **普通文件：** `pread`/`pwrite` 在发起时即完成（统一缓冲缓存让它们很快）。
  `pread` 返回 `ESPIPE`（管道、套接字、FIFO）或 `ENXIO`（终端）时回到就绪
  路径。以 `O_APPEND` 打开的描述符写在文件末尾。
- **定时器：** 一次 sleep 是每线程定时器堆中的一个节点；事件循环的 `kevent()`
  等待以最早的截止时间为界。设置与取消定时器都不需要系统调用。操作系统仍会合
  并定时器唤醒：1 ms 的截止时间约在 1.25 ms 后唤醒，与 libuv 及任何
  `kevent()` 超时相同。
- **事件循环进入内核的时机：** 内核中没有任何工作的一轮（只有定时器，或所有
  操作都在发起时完成）不做系统调用。一轮结束后若没有可运行的任务，这一轮不再
  单独轮询：下一步阻塞的 `kevent()` 会在同一次调用中收割同样的事件。在 macOS
  26 上，一次什么也没找到的零超时 `kevent()` 约需 12 µs，因此非阻塞轮询先以零
  超时的 `select()` 询问 kqueue 描述符（约 0.2 µs）。在仍有任务排队时，每 61
  轮轮询一次内核（与 tokio 的间隔相同）。当流量持续时（上一次等待在 50 µs 内
  得到响应），等待以 50 µs 为上限而不是无限期：在 macOS 上，截止时间很近的等待
  醒得更快，这对一次回环 TCP 往返约有 7% 的收益。第一次超时且什么也没等到的
  等待会结束这一状态。
- **监视（watch）**（`std/sys/events` 的 poll 句柄、`std/fs/watch`）：它们共
  用每线程一个的监视 kqueue，并嵌套在事件循环的 kqueue 中。被监视的描述符会结
  束一次阻塞等待；目录监视在目录的 vnode 事件发生时重新扫描，另外至多每 50 ms
  扫描一次，以发现对已有条目的写入——只有重新扫描才能看到这类写入。

### 各后端的操作生命周期一致

- **关闭描述符会结束其上仍在等待的操作**：它们以 `-EBADF` 完成（kqueue、
  epoll 与 io_uring 相同——环形队列会取消自己的请求，因为 io_uring 请求持有
  自己的文件引用，否则会比描述符活得更久）。这也包括对一个已打开描述符执行
  `dup2`（它会关闭该描述符）。运行时曾在其上等待过的描述符，请通过
  std 关闭（`file.close`、`tcp.close`、`pipe.dup2`），而不是直接调用 `libc` 的
  `close`：后端无法感知它没有被告知的关闭。
- **同一流套接字上的并发接收：** kqueue 与 epoll 按发起顺序完成它们；io_uring
  不保证顺序（较晚的 `recv` 可能拿到下一批字节）。每个字节仍只会到达一个
  `recv`。
- **中止任务会取消它正挂起其中的操作**，因此被中止的 `recv` 不会吞掉本应由
  后续 `recv` 读到的数据。
- **`std/net` 流向已关闭的对端写入时会抛出错误**（`IoError.BrokenPipe` 或连
  接重置），而不是触发默认动作为终止进程的 `SIGPIPE`。`TcpStream`/`UnixStream`
  的写入经由 `std/sys` 的 `stream_write`：在 macOS 上是 `write(2)`，std 会为
  它连接或接受的每个流设置 `SO_NOSIGPIPE`；在 Linux 上是
  `send(MSG_NOSIGNAL)`。底层 `std/sys` 的 `send` 原样传递调用者给出的标志。
- **`send`/`recv`/`sendto`/`recvfrom` 的套接字可以是阻塞或非阻塞的**：
  就绪型后端以 `MSG_DONTWAIT` 尝试这些调用。在 macOS 与 epoll 后端上，
  `accept`、`connect` 以及对管道或终端的 `read`/`write` 需要非阻塞描述符
  （std 创建的每个套接字与管道都是非阻塞的）；阻塞描述符会在调用期间阻塞
  事件循环线程。io_uring 两种模式都能处理。
- 向 backlog 已满的监听者发起 Unix 域 `connect` 时，io_uring 会一直重试直到
  连接成功；epoll 回退则报告 `EAGAIN`——就绪通知无法表达“backlog 有空位”。
