# 线程安全

`unsafe(...)` 之外的代码在设计上**没有数据竞争**。所有跨线程的可变共享操作都通过 `std/sync/` 中经过审计的同步原语进行。在无同步的情况下跨线程共享状态是编译错误。

## 保证

这是本页规则的设计目标。它们建立在借用检查器之上，而借用检查器存在漏洞（[已知缺口](#已知缺口)）。

> 对于任何不写 `unsafe(...)` 且仅使用 `std/` 中原语的程序，所有跨线程的可变共享访问都由同步原语中介。该程序在 C11 内存模型下是无数据竞争的。

线程体中的 panic 会结束整个进程：其他线程不会继续运行，`join` 也永远不会返回 panic，因此没有线程会读到 panic 线程写了一半的数据。

## Send 与 Sync 特质

与 Rust 一样，两个标记特质回答两个不同的问题：

- **`Send`**：该类型的值可以被**移动**到另一个线程。通道的载荷和被派生的闭包都以这种方式跨线程。
- **`Sync`**：该类型的值的多个副本可以被多个线程同时**读取**。`Arc` 的载荷（`Mutex(T)`、`AtomicUsize`、只读数据）和模块级全局变量都以这种方式共享。

### 自动派生

两者都为结构体、枚举、联合体、元组和数组自动派生：

| 该类型的值                                                    | `Send`                      | `Sync`                      |
| ------------------------------------------------------------- | --------------------------- | --------------------------- |
| 基本类型（`i32`、`bool`、`f64` 等）                           | 是                          | 是                          |
| 结构体、枚举、联合体、元组或数组                              | 当且仅当每个字段都是 `Send` | 当且仅当每个字段都是 `Sync` |
| 非原子单元（`Rc(T)`）                                         | 否                          | 否                          |
| 原子对象（`Arc(T)`）                                          | 当且仅当每个字段都是 `Sync` | 当且仅当每个字段都是 `Sync` |
| 裸指针 `*(T)`                                                 | 否                          | 否                          |
| `Dyn(Trait)`                                                  | 仅当写成 `Dyn(Trait, Send)` | 仅当写成 `Dyn(Trait, Sync)` |
| 闭包                                                          | 见下文                      | 见下文                      |

```yo
// 所有字段都是 Send 和 Sync → Point 也是
Point :: struct(x : i32, y : i32);

// 非原子单元两者都不是 —— 它的计数不是原子的
Shared :: Rc(String);

// 裸指针两者都不是：没有任何东西说明谁拥有被指向的值
Raw :: struct(p : ?*u8);
```

原子对象的所有句柄共享同一个载荷，所以只有当该载荷是 `Sync` 时它才是 `Send`。`std/sync` 的类型不是原子对象：它们是带显式实现的值（见[共享 `std/sync` 值](#共享-stdsync-值)）。`Mutex(T)` 一次只把 `T` 交给一个线程，所以只要 `T` 是 `Send`，它就是 `Sync`，`Arc(Mutex(T))` 因此可以共享一个只是 `Send` 的 `T`。

标准库类型遵循同样的划分。在线程之间共享载荷的类型要求 `Sync`：`Arc(T)`、`RwLock(T)`（并发的读守卫）和 `OnceLock(T)`（`get` 把 `&T` 借给共享该单元的每个线程）要求 `T <: (Send, Sync)`。一次只把载荷交给一个线程的类型只要求 `Send`：`Mutex(T)` 和 `Channel(T)` 要求 `T <: Send`。`OnceLock(T)` 在 `T <: Send` 时同样是 `Send` 的，只有共享它才要求 `Sync`。因此，一个是 `Send` 但用 `impl(T, !(Sync()))` 退出 `Sync` 的类型可以放进 `Mutex` 或通过 `Channel` 传递，但不能放进 `Arc`。

`String`、`ArrayList(T)`、`HashMap(K, V)`、`HashSet(T)`、`Deque(T)` 和 `BTreeMap(K, V)` 唯一地拥有自己的缓冲区：它们是值，移动一个值就是交出它唯一的所有者。`String` 是 `Send` 与 `Sync` 的；集合的元素是 `Send`（`Sync`）时，集合也是。`String` 或 `ArrayList(String)` 可以移入 `Thread(...).spawn` 的闭包体、经由 `join()` 取回，也可以通过 `Channel(String)` 传递；移动之后在发送方再使用它是 E0901。`Rc` 对象图只属于它所在的线程（Rust 的规则）；`Rc.try_unwrap` 从唯一持有的 `Rc` 中取出值，该值是 `Send` 时就可以移动。

### 手动的 Send 与 Sync 声明写在 `unsafe(...)` 里

手写的声明是编译器无法检查的，因此写作 `unsafe(impl(MyType, Send()))` 或 `unsafe(impl(MyType, Sync()))`，并附上解释该类型为何可以安全地跨线程移动或共享的 `// SAFETY:` 注释。持有裸指针的类型就是这样选择加入的（std 的 `Channel`、`Waker`），这也让每个这样的声明都可审计。该规则覆盖所有 impl 形式：泛型 impl（`unsafe(impl(generic(T : Type), Holder(T), Send()))`）以及通过 trait 的另一个名字写出的 impl（`S :: Send; unsafe(impl(MyType, S()))`）都是如此。

`Send` 声明也涵盖值的终结：**值可以移动到另一个线程并在那里被释放，因此它的 `drop` 只能触及从任何线程访问都安全的状态。** 只要编译器读得到 `drop`，不论类型声明了什么它都会检查。泛型的 `drop` 它读不到，所以一个 `Drop` impl 由你自己编写且为泛型的值，只有在其类型带有该声明时才能在另一个线程上被释放：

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
// SAFETY: `drop` 只触及一个原子计数器。
unsafe(impl(generic(T : Type), where(T <: Send), Slot(T), Send()));
main :: (fn() -> unit)({
  _before := g_open.fetch_add(i32(1), MemoryOrder.AcqRel);
  s := Slot(i32)(value : i32(7));
  t := Thread(i32).spawn({ s }(io : Io) => s.value);
  assert(t.join() == i32(7), "the thread read the value and dropped the slot");
});
export(main);
```

没有这条声明，`spawn` 就是 E0602。

## 原子对象 vs 普通单元

|                | 非原子单元             | 原子对象                            |
| -------------- | ---------------------- | ----------------------------------- |
| **引用计数**   | 非原子 RC（线程本地）  | 原子 RC（线程安全）                 |
| **跨线程共享** | 不允许（非 Send）      | 允许（所有字段都是 Sync 时为 Send 和 Sync） |
| **示例**       | `Rc(T)`                | `Arc(T)`                            |

### 共享 `std/sync` 值

`Mutex(T)`、`RawMutex`、`RwLock(T)`、`Condvar`、`Barrier`、`Semaphore`、`WaitGroup`、`Once`、`OnceLock(T)` 和 `Atomic*` 类型与 Rust 一样是只能移动的值。它们的状态（操作系统原语、C11 原子量、受保护的数据）存放在私有的 `Box` 中，每个方法都以 `self : &Self` 为接收者：类型修改的是它自己的内部。`Mutex(T)`、`RwLock(T)` 与 `OnceLock(T)` 的受保护数据位于 `UnsafeCell` 中——编译器据此识别内部可变性的那个原语（`MEMORY_SAFETY.md`）；宣称 `Send` 却持有引用的类型在此处会被拦住（E0909）。会留下两个所有者的复制是 E0901。线程通过 `Arc` 共享它（`Arc(Mutex(T))`、`Arc(AtomicUsize)`）：用 `Arc.new(...)` 创建，给每个共享者一个它自己的 `Arc.clone(...)`，并在线程闭包中按值捕获这个克隆。`mine.*` 指称共享的值，其 `&Self` 接收者借用它：`mine.*.store(...)`、`total.*.with_lock(v => ...)`、`n.*.fetch_add(...)`。

```yo
{ AtomicBool, MemoryOrder } :: import("std/sync/atomic");
{ Thread } :: import("std/thread");
{ assert } :: import("std/assert");

local_data := MyList.new(); // 值：只有一个所有者，留在本线程

ready := Arc.new(AtomicBool.new(false));
mine := Arc.clone(ready); // 被派生线程的句柄
t := Thread(unit).spawn({ mine }(io : Io) => {
  mine.*.store(true, MemoryOrder.Release);
});
t.join();
assert(ready.*.load(MemoryOrder.Acquire), "the thread stored true");
```

`Channel(T)` 本身就是句柄：它持有队列的 `Arc`，所以 `ch.clone()` 是同一个队列上的另一个句柄，队列随最后一个句柄释放。隐式复制在这里同样是 E0901。`Sender(T)` 的克隆会挂上一个被计数的生产者，而 `Receiver(T)` 既不能克隆也不能复制（[PARALLELISM.md](PARALLELISM.md)）。

## 安全代码中禁止原子字段修改

在安全代码中，通过原子对象写入是**编译时错误** —— 字段与索引赋值，以及任何进入它的、其被调用者可能通过该参数写入的 `&mut` 路径（传给 `&mut T` 参数的实参，或接收者为 `self : &mut Self` 的方法）：

```yo
a := Arc.new(i32(0));
a.* = i32(5); // 错误：不能写入原子对象字段
c := Arc.new(Counter(n : i32(0)));
c.*.bump(); // 错误：不能在原子对象 'c' 上调用 &mut self 方法
bump_by_ten(&mut c.*); // 错误：不能传递以原子对象 'c' 为根的 &mut 参数
```

局部副本是值，所以 `k := c.*; k.bump()` 没问题（它修改的是副本）；`Mutex.with_lock` 的 `v : &mut T` 是参数，所以闭包体可以通过 `v` 写入；`self : &Self` 方法（例如 `${c.*.n}` 中 `Display` 的方法）也没问题，因为它不能写入。

这阻止了最常见的数据竞争来源——两个线程在无同步的情况下写入同一块内存。要修改共享状态，请组合正确的原语：

| 想要...           | 使用                                                      |
| ----------------- | --------------------------------------------------------- |
| 共享原子计数器    | `Arc(AtomicI32)` → `counter.*.fetch_add(i32(1), ...)`     |
| 共享锁定可变数据  | `Arc(Mutex(T))` → `arc.*.with_lock((v) => { ... })`       |
| 共享多读/单写数据 | `Arc(RwLock(T))` → `arc.*.with_read` / `arc.*.with_write` |
| 共享不可变配置    | `Arc(T)`（构造后只读）                                    |

写在 `unsafe(...)` 里的写入不受此规则约束——这就是 `std/sync/` 原语在获取锁后修改其内部状态的方式。

## 原子包装器和 MemoryOrder

`std/sync/atomic.yo` 提供基于 C11 `<stdatomic.h>` 的高级原子包装器：

| 类型                                                 | C 底层类型                                                         | 用途                            |
| ---------------------------------------------------- | ------------------------------------------------------------------ | ------------------------------- |
| `AtomicBool`                                         | `atomic_bool`                                                      | 布尔标志（closed、done、ready） |
| `AtomicI8` / `AtomicI16` / `AtomicI32` / `AtomicI64` | `atomic_schar` / `atomic_short` / `atomic_int` / `atomic_llong`    | 有符号整数计数器                |
| `AtomicU8` / `AtomicU16` / `AtomicU32` / `AtomicU64` | `atomic_uchar` / `atomic_ushort` / `atomic_uint` / `atomic_ullong` | 无符号整数计数器                |
| `AtomicUsize`                                        | `atomic_size_t`                                                    | 集合大小、索引                  |
| `AtomicIsize`                                        | `atomic_ptrdiff_t`                                                 | 有符号索引、偏移量              |

每个包装器提供 `load`、`store`、`swap` 和 `compare_exchange`。每个**整数**包装
器还提供完整的读-改-写族——`fetch_add`、`fetch_sub`、`fetch_and`、`fetch_or`、
`fetch_xor`、`fetch_min`、`fetch_max`——它们都返回操作**之前**的值，并在溢出时
回绕，与 C11 `atomic_fetch_*` 完全一致。`AtomicBool` 不提供这些方法：它不是整
数原子类型。

所有方法的接收者都是 `self : &Self`，也就是每个 `std/sync` 类型使用的接收者：
写入由 C11 操作完成，而不是 Yo 的位置写入，所以共享借用就足够了（相当于 Rust 中
`AtomicUsize` 的 `&self`）。只有 `compare_exchange` 的 `expected` 是 `&mut`，因为
交换失败时会把实际观测到的值写回它。`Atomic*` 是只能移动的值，它的 C11 原子对象
存放在私有的 `Box` 中；线程以 `Arc(AtomicUsize)` 的形式共享它
（[见上文](#共享-stdsync-值)）。每个操作都需要显式的 `MemoryOrder`：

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

// 完整的读-改-写族，适用于每一种整数原子类型：
bits := AtomicU32.new(u32(0));
bits.fetch_or(u32(4), MemoryOrder.AcqRel); // 置位
bits.fetch_and(u32(4294967291), MemoryOrder.AcqRel); // 清位
bits.fetch_xor(u32(1), MemoryOrder.AcqRel); // 翻转
high_water := AtomicUsize.new(usize(0));
high_water.fetch_max(usize(512), MemoryOrder.AcqRel);
```

`MemoryOrder` 枚举值：`Relaxed`、`Acquire`、`Release`、`AcqRel`、`SeqCst`。

没有 `Consume`。C11 有这个顺序，但所有生产编译器都会把它提升为 `Acquire`，
因此这个名字承诺的屏障比任何目标实际生成的都更弱；Rust 出于同样的原因也
省略了它。请使用 `Acquire`。

操作无法合法采用的顺序——load 上的 `Release`、store 上的 `Acquire`、两者上的
`AcqRel`——会 panic，而不是被静默重新解释。

每个操作需要**显式**内存顺序——没有默认的 `SeqCst` 以避免意外的性能成本。

模块还导出 `fence(order)`，它下降为 C11 `atomic_thread_fence`。原子操作自身的
内存顺序只约束围绕**该对象**的访问，而屏障约束调用线程之前和之后的所有内存访
问——这正是让一个线程上的 `Relaxed` 存储与另一个线程上的 `Relaxed` 加载配对的
机制。

`AtomicI32` 的 `fetch_add`/`sub`/`and`/`or`/`xor` 直接下降为 C11 的
`atomic_fetch_*_explicit` 泛型宏——它是 `std/libc/stdatomic.yo` 唯一为其绑定这
些宏的原子类型，因为 `c_include` 绑定以 C 符号名为键，每个宏只能有一个 Yo 绑
定。其余类型，以及所有类型的 `fetch_min`/`fetch_max`（C11 根本没有原子
min/max），都在该类型的 `__yo_atomic_compare_exchange_*` 原语之上运行强
compare-exchange 循环。该循环是无锁的，产生相同的返回值和相同的回绕语义，只是
在竞争下会多一次重试。

## Mutex(T) — 闭包作用域锁定

`std/sync` 中的每把锁都记录持有者，因此误用在每个平台上都是带有 API 名称的 **panic**，而不是操作系统原语的未定义行为：持有线程再次加锁、其他线程解锁、未持有 `m` 时调用 `Condvar.wait_with(m, v)`、以及 `Once` 初始化器重入自己的 `Once`，都会触发陷阱。`try_with_lock` 对持有者在 Windows 上也返回 `.None`（底层 `CRITICAL_SECTION` 本会递归进入）。

`Mutex(T)` 将受保护的数据包装在锁内部。通过闭包进行访问：

```yo
{ Mutex } :: import("std/sync/mutex");

counter := Mutex(i32).new(i32(0));

// 通过 with_lock 进行线程安全的修改
counter.with_lock(v => {
  v.* = (v.* + i32(1));
});

// 返回值通过 with_lock 传出
new_value := counter.with_lock(v => (v.* + i32(1)));
```

`Mutex(T)` 是只能移动的值；要从多个线程加锁，就以 `Arc(Mutex(T))` 的形式共享它，并给每个线程一个它自己的 `Arc.clone(...)`：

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

闭包接收 `v : &mut T` — 一个**二级引用**，它：

- 可以通过 `v` 读取和写入
- 不能存入结构体字段
- 不能从闭包中返回
- 不能被 `Send` 闭包捕获

这由编译器在结构上保证，因此锁的窗口不能逃逸闭包作用域。没有用户可见的守卫类型或生命周期需要管理。

解锁是自动的——私有解锁器对象在闭包返回时释放锁，保证结构化解锁配对。

**可重入锁定会 panic。** 同一线程在同一个互斥锁的 `with_lock` 内部再次调用 `with_lock`，会在所有平台上以 `Mutex: locked again by the thread that already holds it` panic，而 Rust 的 `std::sync::Mutex` 可能死锁或 panic。Yo 不提供可重入互斥锁。

**等待 `Condvar`** 会在线程停放期间释放互斥锁，所以等待要接收函数体借到的那个值：`cv.wait_with(m, v)`，带期限时用 `cv.wait_timeout_with(m, v, timeout)`。在此期间，其他线程可能修改或替换该值。因此，在等待之前取得、在等待之后使用的指向它内部的引用是 E0911；等待返回后，`v` 本身可以继续使用。如果 `v` 不是 `m` 的值，则会 panic。

```yo
{ Mutex } :: import("std/sync/mutex");
{ Condvar } :: import("std/sync/condvar");

wait_until_ready :: (fn(m : &Mutex(bool), cv : &Condvar) -> unit)(
  m.with_lock({ &m, &cv }(ready) => {
    // 唤醒可能是虚假的：再次检查条件。
    while(!ready.*, {
      cv.wait_with(m, ready);
    });
  })
);
```

在单个线程上，对应的闭包作用域类型是 `RefCell(T)`（`std/sync/refcell`）：`with` 和 `with_mut` 在运行时检查独占性，冲突时 panic 而不是阻塞。`RefCell` 在 `T` 是 `Send` 时是 `Send`，但永远不是 `Sync`，因此 `Arc(RefCell(T))` 会被拒绝：跨线程请使用 `Arc(Mutex(T))`。

对于只需读取和替换的 `Copy` 值（计数器、标志），`Cell(T)`（`std/sync/cell`）更轻量：`get`/`set`/`replace`/`take` 按拷贝存取，不借出任何东西，也不会 panic。`Cell` 在 `T` 是 `Send` 时是 `Send`，但永远不是 `Sync`，因此 `Arc(Cell(T))` 同样会被拒绝：跨线程请使用原子类型。

## 模块级全局变量

模块级运行期绑定（在任何函数之外的 `name := init` 或 `(name : T) = init`）是一个被所有线程共享的静态变量。它是不可变的（Rust 的 `static`），除非它的名字被包在 `mut(...)` 里（`mut(name) := init`、`(mut(name) : T) = init`，在 `thread_local(...)` 里同样可用），这使它成为 Rust 的 `static mut`。写入不可变的全局变量是 E0917；把 `mut(...)` 全局变量或它下面的位置借给调用是 E0916（先把它读到局部变量里）。详见[错误参考](ERROR_DIAGNOSTICS.md)。在安全代码中：

- 在另一个线程上运行的闭包（`Thread.spawn` 的闭包体、线程池任务、`spawn_blocking` 回调 —— 任何绑定到 `Impl(FnOnce(...), Send)`、`Impl(Fn(...), Send)` 或 `Impl(Fn(...), Sync)` 的闭包）不能直接或经由它调用的任何函数触及类型不是 `Sync` 的全局变量。全局变量被所有线程共享，所以问题在于共享。非原子引用计数的全局变量（`Rc`）对主线程仍然合法，但通过这样的句柄读取字段会更新引用计数，所以其他线程不能碰它；
- 在任何地方被**写入**的 `Sync` 值类型全局变量（标量或内部不含引用的结构体）—— 被赋值、以它为根做字段或索引写入、或交给被调用者会通过其写入的 `&mut` 参数 —— 是可变静态变量，在另一个线程上运行的闭包不能触及它。只在一个线程上读写时，它是普通的全局变量；被所有线程读取但从不写入时，它是共享常量。错误报在编译器第二个看到的那个位置上，并指出另一个位置。

“它调用的任何函数”也包括隐式运行的代码：析构函数在其值消亡的地方运行，所以在线程上消亡的值（捕获的值、从 `Channel` 收到的值、`Dyn(..., Send)` 的载荷）会带上它的 `Drop` impl 所触及的东西；标准库函数（`xs.contains(&k)`、`println(&a)`）会带上它所调用的用户 trait impl 所触及的东西。标准库自己的全局变量是它经过审计的基础。`Drop` impl 是泛型且定义在标准库之外的类型，其值不能在另一个线程上消亡：它的 `drop` 在检查之后才被特化，无法判断它触及什么。

经由 trait 对象的调用在调用处没有函数体，所以虚表在创建 `Dyn` 的地方检查。`Dyn(..., Send)` 或 `Dyn(..., Sync)` 可能在另一个线程上使用，因此无论在哪里创建，它的任何方法都不能触及这样的全局变量。在另一个线程上运行的代码里创建的、不带这两个标记的 `dyn(...)` 受同样规则约束，因为该线程可以调用它：虚表中的每个方法都计入，无论是否被调用。

```yo
LIMIT :: i32(5); // 常量：任何线程都可读
hits := AtomicI32.new(i32(0)); // 原子量：Sync 的共享状态，可以
(thread_local(mut(scratch)) : i32) = i32(0); // 每线程可变状态：可以
mut(g) := ArrayList(i32).new(); // 只在主线程上可用
fill :: (fn() -> unit)({
  g.push(i32(1));
});
Thread(unit).spawn(io => {
  fill();
}); // 错误：闭包调用了触及 g 的 fill
(mut(counter) : i32) = i32(0);
bump :: (fn() -> unit)({
  counter = (counter + i32(1));
}); // 单独来看没问题……
Thread(i32).spawn(io => counter); // 错误：……但另一个线程读取了 counter
```

## 跨线程的函数与闭包

一个函数值是 `Send` 的，当且仅当**它捕获的状态**是 `Send` 的，并且**它的代码触及的东西**符合上面的全局变量规则；当它捕获的状态是 `Sync` 且代码符合同样的规则时，它是 `Sync` 的。**借用**其捕获的闭包（传给借用参数的字面量，其捕获留在调用者的栈帧中）永远不是 `Send`。函数类型本身回答不了这个问题：同一签名的两个函数共享同一个类型，而一个什么都不捕获的闭包照样会运行代码。所以编译器在能看到值的地方判断这个值：

- **派生与任务闭包体**：直接写进 `Send` 位置的闭包字面量（`Thread.spawn` 的闭包体、线程池任务、`spawn_blocking` 回调）在书写处检查。
- **传入的函数值**：传给 `Impl(Fn(...), Send)` 参数的具名函数或闭包在调用处判断。
- **泛型约束**：绑定到 `where(T <: Send)` 或 `where(T <: Sync)` 参数的函数同样判断：`Arc.new(f)`（两者都判断）、`Channel(type_of(f))`、泛型的 `g(f)`。
- **被捕获的函数**：被另一个线程的闭包捕获的闭包，按被捕获的值判断。
- **`Sync` 位置**：`Impl(Fn(...), Sync)` 参数对 `Sync` 做同样的检查：捕获了 `Rc` 的闭包不是 `Sync`，代码触及非 `Sync` 全局变量的闭包也不是。

编译器看不到值的裸 `fn(...)` 类型**不是 `Send`**：结构体字段、集合元素、`Channel(fn() -> unit)` 的载荷，以及被另一个线程的闭包捕获的普通局部变量 `f := count`，都属于这种情况。承载这一承诺的函数类型是 `Impl(Fn(...), Send)`，应写成 `(f : Impl(Fn(Io) -> unit, Send)) = count`。一个值只在被转换成它的地方检查一次（参数、返回值、带类型声明的绑定）。

```yo
mut(g) := ArrayList(i32).new(); // 只在主线程上可用
hits := AtomicI32.new(i32(0));
fill :: (fn(io : Io) -> unit)({
  g.push(i32(1));
});
count :: (fn(io : Io) -> unit)({
  hits.fetch_add(i32(1), MemoryOrder.AcqRel);
  ();
});
Thread(unit).spawn(count); // 可以：count 只触及原子对象
Thread(unit).spawn(fill); // 错误：fill 的代码触及 g
(k : Impl(Fn() -> unit)) = (
  () => {
    g.push(i32(2));
  }
);
a := Arc.new(k); // 错误：k 的代码触及 g
Holder :: struct(f : (fn(io : Io) -> unit));
h := Holder(f : count);
Thread(unit).spawn((io : Io) => {
  (h.f)(io);
}); // 错误：Holder 有一个裸 fn 字段
```

## 负向实现 — 选择退出 Send 与 Sync

可以通过 `!(Send)` / `!(Sync)` 明确退出自动派生的 `Send` 或 `Sync`：

```yo
impl(MyHandle, !Send()); // MyHandle 不是 Send
impl(MyHandle, !Sync()); // 也不是 Sync
```

该 impl 无论写在模块的什么位置都有效，可以在使用该类型的代码之前或之后。包含 `MyHandle` 的类型既不是 `Send` 也不是 `Sync`。

标准库用它来标记：

- **`JoinHandle(T)`** — 异步任务句柄位于派生者的事件循环线程上
- **`Io`** — 异步运行时是每线程一个

两者都声明了 `!(Send())` 和 `!(Sync())`。负向实现**不**需要 `unsafe(...)` —— 它们是限制性的（去掉一项能力），绝不是放宽性的。

负向实现写在声明该类型的模块中；写在其他地方是 E0641。其他模块可能使用该类型却没有导入你的模块，因此不会知道这个 impl。要让另一个模块的类型退出，用你自己的结构体持有它，并为这个结构体写 impl：

```yo
{ String } :: import("std/string");
LocalName :: struct(text : String);
impl(LocalName, !Send());
```

## 字段可见性 — `_` 前缀约定

名称以 `_` 开头的字段仅对定义类型的**文件和目录**私有：

```yo
// 在 std/sync/mutex.yo 中：
Mutex :: (fn(comptime(T) : Type, where(T <: Send)) -> comptime(Type))(
  struct(_state : Box(_MutexState(T)))
);
```

用户代码**无法**访问 `mutex._state`，因此也够不到其中的 `_value` 与 `_core` —— 编译器会拒绝跨目录的 `_` 前缀字段访问。这堵上了同步内部读取的漏洞（不获取锁就读取 `mutex._value`）。

同一目录内的访问是被允许的 —— `std/sync/` 中的文件可以互相访问对方带 `_` 前缀的内部成员。

不带 `_` 前缀的字段（如 `arc.*`）在安全代码中可读但不可写（见上文“安全代码中禁止原子字段修改”）。

## 信任边界

| 层次                         | 信任内容                       | 强制执行                            |
| ---------------------------- | ------------------------------ | ----------------------------------- |
| **用户代码**（不写 `unsafe(...)`） | 无                             | 所有跨线程共享通过 `std/sync/` 原语；手动 Send 与 Sync 实现被拒绝；原子对象写入被拒绝（字段与索引赋值、`&mut` 参数、`&mut self` 接收者）；跨线程的函数值按其捕获与其代码触及的东西判断，裸 `fn` 字段或载荷不是 Send |
| **`std/` 函数体** | 它们自己的模块级全局变量已同步（`std/log` 在互斥锁下，`std/env` 读写的环境变量和 html 表各在一把锁下）；`Drop` impl 只释放存储并 drop 元素 | 检查仍跟随标准库函数体发出的每个调用，所以标准库在线程上调用的用户 trait impl 或闭包像用户代码一样被检查，标准库容器 drop 的元素通过其类型参数被检查 |
| **`std/sync/`** | 原语正确实现合约               | 手动 Send 与 Sync 需要 `// SAFETY:` 注释；每个 `std/sync` 类型（私有 `Box` 中的操作系统原语、C11 原子量或裸指针）以此选择加入；其他原子对象必须拥有 `Sync` 字段 |
| **代码生成运行时**           | 原子 RC 操作使用正确的内存顺序 | 递增使用 C11 `atomic_fetch_add_explicit(..., relaxed)`，递减使用 `atomic_fetch_sub_explicit(..., acq_rel)`。 |
| **`extern("c", ...)`**       | C 函数可重入安全               | 不在范围内 —— 与内存安全检查相同的审计边界。 |

## 未覆盖的内容

- **死锁预防**：与 Rust 相同，锁的顺序由使用者负责。
- **`AtomicPtr(T)`**：没有泛型原子指针。对它所持指针的每次使用都要写在 `unsafe(...)` 里。
- **`unsafe(...)` 内部以及你调用的 C 代码中的竞争**。ThreadSanitizer 能发现一次运行所触及的竞争：`YO_TEST_SANITIZE=thread yo test`（Linux 与 macOS）。Yo 自己的 CI 就这样运行它的线程测试。

## 已知缺口

本页的线程规则没有已知缺口。它们建立在借用检查器之上，而借用检查器有自己的已知漏洞（[MEMORY_SAFETY.md](MEMORY_SAFETY.md#这个模型不保证什么)）：触及这些漏洞的程序可能产生数据竞争。

## 参见

- [PARALLELISM.md](./PARALLELISM.md) — Thread、ThreadPool 与 Channel API
- [MEMORY_SAFETY.md](./MEMORY_SAFETY.md) — 内存安全检查
