# 线程安全

本页说明 Yo 中线程如何共享数据，以及编译器拒绝什么。如何启动线程、在线程之间传值，见
[PARALLELISM.md](./PARALLELISM.md)。

这些规则的设计目标是这样一个保证：没有 `unsafe(...)` 的程序**没有数据竞争**。两个线程只能通过 `std/sync`
的类型接触同一份可变数据，其他任何途径都是编译错误。这些规则建立在借用检查器之上，它经过测试，但没有被证明
（[MEMORY_SAFETY.md](./MEMORY_SAFETY.md#这个模型不保证什么)）。

## 共享数据

`Arc` 让多个线程共享一个值，其中的 `Mutex` 让它们逐个修改这个值：

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
{ Mutex } :: import("std/sync/mutex");
{ Thread } :: import("std/thread");

main :: (fn() -> unit)({
  total := Arc.new(Mutex(i32).new(i32(0)));
  mut(threads) := ArrayList(Thread(unit)).new();
  for(i32(1) ..= i32(4), i => {
    mine := Arc.clone(&total); // 每个线程得到自己的句柄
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

| 要共享的 | 使用 |
| --- | --- |
| 没有人修改的数据 | `Arc(T)` |
| 在锁内修改的数据 | `Arc(Mutex(T))`：`m.*.with_lock(v => …)` |
| 常读少改的数据 | `Arc(RwLock(T))`：`l.*.with_read(v => …)`、`l.*.with_write(v => …)` |
| 计数器或标志 | `Arc(AtomicI32)`、`Arc(AtomicBool)`…… |
| 首次使用时创建一次的值 | `Arc(OnceLock(T))`：`c.*.get_or_init(() => …)` |
| 从一个线程交给另一个线程的值 | `Channel(T)`，不需要 `Arc`（[PARALLELISM.md](./PARALLELISM.md#channel---线程间通信)） |

`Arc` 的载荷是只读的，因为其他线程可能同时在读它。在安全代码中，通过句柄赋值是 E0919，以 `&mut` 借出载荷或它的一部分也是：作为实参、调用 `&mut Self` 方法（包括 trait 对象的方法），或用 `for` 做 `&mut` 遍历。即使得到 `&mut` 的函数只读取，也是同样的错误，它的参数应写成 `&T`：

```yo ignore
a := Arc.new(Counter(n : i32(0)));
a.*.n = i32(5); // 错误：`Arc` 的载荷是只读的
a.*.bump(); // 错误：`bump` 接受 `self : &mut Self`
println(`${a.*.n}`); // 读没有问题
```

## `Send` 与 `Sync`

两个没有方法的 trait 说明什么可以跨越线程：

- **`Send`**：该类型的值可以**移动**到另一个线程。
- **`Sync`**：多个线程可以同时**读**该类型的同一个值。

编译器由类型的组成部分推导它们：

| 类型 | `Send` | `Sync` |
| --- | --- | --- |
| 数值、`bool`、`String` | 是 | 是 |
| 结构体、枚举、元组、数组 | 每个字段都是时 | 每个字段都是时 |
| `ArrayList(T)`、`HashMap(K, V)` 等集合 | 元素是时 | 元素是时 |
| `Rc(T)` | 否：它的计数不是原子的 | 否 |
| `Arc(T)`，其中 `T` 是 `Send` 且 `Sync` | 是 | 是 |
| `Cell(T)`、`RefCell(T)` | `T` 是时 | 否 |
| `Mutex(T)`、`Channel(T)` | `T` 是 `Send` 时 | `T` 是 `Send` 时 |
| `RwLock(T)` | `T` 是 `Send` 且 `Sync` 时 | 同左 |
| `OnceLock(T)` | `T` 是 `Send` 时 | `T` 是 `Send` 且 `Sync` 时 |
| 原子类型 | 是 | 是 |
| `Dyn(Trait)` | 只有写成 `Dyn(Trait, Send)` 才是 | 只有写成 `Dyn(Trait, Sync)` 才是 |
| 裸指针 | 否 | 否 |
| `Io`、`JoinHandle(T)`：属于某一个事件循环 | 否 | 否 |
| 函数或闭包 | [见下文](#函数与闭包) | [见下文](#函数与闭包) |

检查发生在值跨越线程的地方：线程、线程池任务或 `spawn_blocking` 的捕获和结果必须是 `Send`，`Channel` 或
`Mutex` 的载荷也是。`Arc` 的载荷必须两者都是，因为每个句柄读的是同一个值。不满足的类型是 E0602：

```yo expect=E0602
{ RefCell } :: import("std/sync/refcell");

main :: (fn() -> unit)({
  // 两个线程可能同时借用这个单元。请用 `Mutex`。
  _shared := Arc.new(RefCell(i32).new(i32(1)));
});
export(main);
```

`Mutex(T)` 对 `T` 的要求比 `Arc(T)` 少：它一次只放进一个线程，所以 `Mutex(RefCell(i32))` 可以共享。

### 选择退出

必须留在自己线程上的类型可以声明这一点，含有它的类型也随之留下：

```yo
{ String } :: import("std/string");

WindowHandle :: struct(title : String);
impl(WindowHandle, !Send());
impl(WindowHandle, !Sync());
```

这样的否定 impl 要写在声明该类型的模块里（E0641）。对于别的模块的类型，把它包进自己的结构体。

### 选择加入

含有裸指针的类型两者都不是。如果你知道它是安全的，就在 `unsafe(...)` 里声明，并写下理由：

```yo
Buffer :: struct(_ptr : ?*u8, _len : usize);
// SAFETY: 缓冲区只有一个所有者，没有别的东西保留它的指针。
unsafe(impl(Buffer, Send()));
```

这个声明也涵盖值的终点：它可能在另一个线程上被丢弃，所以它的 `drop` 只能触及从任何线程访问都安全的东西。对于你自己写的、带泛型 `Drop`
impl 的泛型类型，编译器无法检查那个 `drop`。即使每个字段都是 `Send`，这样的值也要有这个声明才能跨越线程：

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
// SAFETY: `drop` 只触及一个原子计数器。
unsafe(impl(generic(T : Type), where(T <: Send), Slot(T), Send()));

main :: (fn() -> unit)({
  s := Slot(i32)(value : i32(7));
  t := Thread(i32).spawn({ s }(io : Io) => s.value);
  println(`${t.join()} ${open.load(MemoryOrder.Acquire)}`); // 7 0
});
export(main);
```

没有这个声明，`spawn` 是 E0602。

## `std/sync` 的类型

除 `Channel` 外，它们都是只能移动的值，所有方法都接受 `&self`。用 `Arc` 共享，并给每个线程一个自己的
`Arc.clone(...)`。每个类型有自己的模块（`std/sync/mutex`），`import("std/sync")` 则包含除 `Cell` 以外的全部。

| 类型 | 方法 |
| --- | --- |
| `Mutex(T)` | `with_lock(f)`；`try_with_lock(f)`，已上锁时为 `.None` |
| `RwLock(T)` | `with_read(f)` 可供多个线程同时使用，`with_write(f)` 只供一个；`try_with_read`、`try_with_write` |
| `Condvar` | `wait_with(&mutex, v)`、`wait_timeout_with(&mutex, v, limit)`、`notify_one()`、`notify_all()` |
| `OnceLock(T)` | `get_or_init(f)`、`get()` |
| `Once` | `call_once(f)`、`is_done()` |
| `Semaphore` | `with_permit(f)`、`acquire()`、`try_acquire()`、`release()`：同时最多 `n` 个线程 |
| `Barrier` | `wait()`：等到 `n` 个线程都到达 |
| `WaitGroup` | `add(n)`、`done()`、`wait()`：等到计数为 0 |
| `RawMutex` | `lock()`、`unlock()`、`try_lock()`：不带数据的锁 |
| `AtomicI32`、`AtomicBool`…… | [见下文](#原子类型) |
| `RefCell(T)`、`Cell(T)` | 用于单个线程（[SHARED_OWNERSHIP.md](./SHARED_OWNERSHIP.md)） |

它们等待时会阻塞整个线程，以及其上的所有异步任务。任务之间请用 `std/async/mutex` 和 `std/async/channel`
（[ASYNC_AWAIT.md](./ASYNC_AWAIT.md#任务之间的通道和锁)）。

### `Mutex`

`with_lock` 把数据以 `v : &mut T` 借给一个闭包，并返回闭包的返回值。闭包结束时释放锁，提前 `return`
也一样。这个引用不能离开闭包，所以没有锁就没有代码能接触到数据。

- 持有锁的线程再次对它上锁会 **panic**：
  `Mutex: locked again by the thread that already holds it`。其他锁也是如此：在每个系统上，用错都是带消息的 panic。
- 没有 Rust 那样的中毒（poisoning）。panic 会结束进程，所以不会有线程看到改到一半的数据。
- 如果两个线程以不同的顺序获取两把锁，没有什么能防止死锁。请在所有地方按同一个顺序获取。

只要还有读者持有 `RwLock`，新的读者就能进入，即使有写者在等待。如果读从不停歇，写者就永远进不去。

### 等待条件

`Condvar` 让线程睡眠，直到另一个线程报告有变化。条件本身是由 `Mutex` 保护的数据，并且要在循环中检查，因为线程可能无缘无故地醒来：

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
      s.*.changed.wait_with(&s.*.ready, r); // 睡眠期间释放锁
    });
  });
  println("ready");
  t.join();
});
export(main);
```

等待要接收 `r`，即 `with_lock` 给出的 `&mut T`，因为在此期间其他线程可能修改或替换这个值。因此，在等待之前取得、在等待之后
使用的、指向该值内部的引用是 E0911：请重新取得它。等待返回后，`r` 本身可以继续使用。如果 `v` 不是该互斥锁的值，则会 panic。

## 原子类型

原子类型是一个数或一个标志，多个线程不用锁就能读取和修改它：`AtomicBool`、`AtomicI8` 到 `AtomicI64`、`AtomicU8`
到 `AtomicU64`、`AtomicUsize` 和 `AtomicIsize`。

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

- 每个原子类型都有 `load`、`store`、`swap` 和 `compare_exchange`。
- 整数原子类型还有 `fetch_add`、`fetch_sub`、`fetch_and`、`fetch_or`、`fetch_xor`、`fetch_min` 和
  `fetch_max`。它们都返回修改**之前**的值，溢出时回绕。
- `compare_exchange(&mut expected, new, success, failure)`：如果原子中是 `expected`，就写入
  `new`；否则返回 `false`，并把实际的值放进 `expected`。

每次调用都要写明 `MemoryOrder`，没有默认值。两种模式就能覆盖大多数程序：

- **计数器**，在线程 join 之后才读取：`Relaxed`。
- **表示其他数据已就绪的标志**：写者用 `Release` 存，读者用 `Acquire` 取。看到标志的线程，也能看到在它之前写下的一切。

`AcqRel` 两者兼有，用于既读又写的操作；`SeqCst` 再加上所有线程一致的顺序。操作不能采用的顺序（例如在 `load` 上用
`Release`）会 panic。`fence(order)` 为当前线程的所有访问排序。

## 模块级绑定

模块顶层的绑定是所有线程共享的同一个值：

```yo
{ println } :: import("std/fmt");
{ Thread } :: import("std/thread");
{ AtomicI32, MemoryOrder } :: import("std/sync/atomic");

LIMIT :: i32(5); // 常量：任何线程都可以
hits := AtomicI32.new(i32(0)); // `Sync`：任何线程都可以
(thread_local(mut(calls)) : i32) = i32(0); // 每个线程各有一份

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

在其他线程上运行的代码不能触及：

- 类型不是 `Sync` 的绑定，例如 `Rc` 或 `RefCell`；
- 程序在任何地方写过的 `mut(...)` 绑定。

“触及”包括这段代码调用的每个函数，以及在那里结束的每个值的 `drop`。两种情况都是 E0602：

```yo expect=E0602
{ Thread } :: import("std/thread");

(mut(counter) : i32) = i32(0);
bump :: (fn() -> unit)({
  counter = (counter + i32(1)); // 只有一个线程使用时没有问题
});

main :: (fn() -> unit)({
  bump();
  t := Thread(i32).spawn((io : Io) => counter);
  _n := t.join();
});
export(main);
```

`thread_local` 只能保存不需要丢弃操作的值：数值，或由这样的值组成的结构体。

## 函数与闭包

当闭包捕获的一切都是 `Send`，并且它的代码只触及其他线程也可以触及的绑定时，它就是 `Send`。编译器在交出闭包或函数的地方检查这一点：
`Thread(T).spawn(f)`、`spawn(&pool, f)`，以及每个类型为 `Impl(Fn(...), Send)` 的参数。借用的闭包（`{ &x }`）永远不是
`Send`（E0909）：线程可能比 `x` 活得更久。

裸函数类型没有说明它背后是什么代码，所以结构体字段、列表或通道中类型为 `fn(...)` 的值**不是**
`Send`。参数用类型 `Impl(Fn(...), Send)` 作出这个承诺，字段用 `Box(Dyn(Fn(...), Send))`。函数在传入或装箱的地方接受检查：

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

所有 trait 对象都是这样。转换为 `Dyn(Trait, Send)` 的 `dyn(...)` 会检查具体类型以及它的方法的代码，之后这个对象就可以跨越线程。

## 不检查的内容

- **死锁**，与 Rust 相同。
- **`unsafe(...)` 中的代码和 C 代码。** 没有原子指针类型：它指向的内容只能在 `unsafe(...)` 里使用。
- **`std` 自身的函数体**，它们用 `unsafe(...)` 构造这些锁。`yo unsafe-report` 会列出位置。

ThreadSanitizer 能找出一次运行中真正发生的竞争：`YO_TEST_SANITIZE=thread yo test`（Linux 和 macOS）。
