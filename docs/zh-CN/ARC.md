# Arc(T) — 基于原子引用计数的共享所有权

`Arc(T)` 用于通过原子引用计数共享单个值的所有权。`Arc` 在 `std/prelude.yo` 中被定义为原子计数单元上的
newtype，因此 `Arc` 与 `Arc.new(...)` 会通过 prelude 自动可用。
`Arc(T)` 本身要求 `T <: (Send, Sync)`，这样就不会把非线程安全的值伪装成可跨线程共享的包装。每个约束各有原因：

- `Sync`：每个句柄都在自己的线程上读取载荷。
- `Send`：最后一个句柄可能在任意线程上被释放，载荷的 `Drop` 就在那个线程上运行（与 Rust 的 `Arc<T>: Send + Sync` 要求 `T: Send + Sync` 相同）。

与 Rust 一样，载荷不必是 `Acyclic`。`Arc` 句柄形成的环会泄漏：见[环](#环)。

在同样的约束下，`Arc(T)` 自身也是 `Send` 和 `Sync`。prelude 显式写出这两个 impl：闭包载荷（`Arc(Impl(Fn() -> unit))`）只能按值、通过它的捕获判断是否为 `Sync`，类型层面的派生看不到这些捕获。

## 定义

```yo
Arc :: (fn(comptime(V) : ?Sized) -> comptime(Type))(
  newtype(_cell : __yo_atomic_cell(V))
);

impl(
  generic(V : Type),
  Arc(V),
  new : (fn(value : V, (alloc : Option(Allocator)) ?= .None, where(V <: (Send, Sync, Escapable))) -> Arc(V))(
    ...
  )
);
```

`alloc : .Some(a)` 把单元放在分配器 `a` 中。默认值 `.None` 把它放在全局分配器上
（见[放置单元](#放置单元)）。

## 什么时候使用 `Arc`

- 当你想在**线程或闭包之间共享一个现有值**时，使用 `Arc(T)`。
- 要共享**自己的类型**，就写一个普通 `struct`，以 `Arc(YourType)` 共享它；需要内部可变性时使用 `Mutex(T)`、`RwLock(T)` 或原子类型。
- 要把值**转移**到另一个线程而不是共享它，就移动它：`Send` 值可以移入派生的闭包或经由 `Channel` 发送。`Rc` 对象图只属于它所在的线程（Rust 的规则）；`Rc.try_unwrap` 从唯一持有的 `Rc` 中取出值。`String`，以及元素为 `Send` 的集合，本身是 `Send` 的，因此按值移动到另一个线程即可。
- `Arc(T)` 只接受同时实现了 `Send` 和 `Sync` 的子类型；`Rc(T)` 两者都不满足。是 `Send` 但不是 `Sync` 的类型（用 `impl(T, !(Sync()))` 退出 `Sync` 的类型）应放进 `Mutex(T)`，由它串行化访问。
- 对函数值（闭包或具名函数）调用 `Arc.new(f)` 时按值判断：它捕获的东西和它的代码触及的东西都必须是 `Send` 且 `Sync` 的（见 [THREAD_SAFETY.md](./THREAD_SAFETY.md)）。

与 Rust 一样，`std/sync` 原语是值而不是句柄：`Mutex(T)`、`RwLock(T)`、
`Atomic*` 类型以及其他锁把状态存放在私有的 `Box` 中，因此复制是 E0901，线程通过
`Arc` 共享它们。用 `Arc.new(...)` 创建，并给每个共享者一个它自己的
`Arc.clone(...)`。`Channel(T)` 是例外：它本身就持有队列的 `Arc`，`ch.clone()`
是该队列上的另一个句柄。

如果你需要共享可变状态，应该把它放在这些原语之后再共享：
`Arc(Mutex(State))`、`Arc(RwLock(State))` 或原子类型的 `Arc`。

## 基本用法

### 创建 Arc

```yo
value := Arc.new(i32(42));
same := Arc(i32).new(i32(42));
```

### 放置单元

`Arc.new(value, alloc : .Some(a))` 从分配器 `a` 分配单元。最后一个句柄
被 drop 时，无论在哪个线程上，单元都通过 `a` 释放。不传 `alloc` 时，单元使用全局
分配器（见 [EXPLICIT_ALLOCATORS.md](./EXPLICIT_ALLOCATORS.md)）。与 `Box.new` 一样，单元直接调用
`a` 的 `alloc`：

```yo
// `alloc_a` 是任意 `Allocator` 值，例如 `Allocator.global()`。
shared := Arc.new(i32(42), alloc : .Some(alloc_a));
```

### 解引用

通过 `.*` 访问内部值，它返回借用访问：

```yo
value := Arc.new(i32(42));
copied := value.*;
assert(copied == i32(42), "inner value is 42");
```

载荷的成员经由 `.*` 访问：`value.*.field`、`value.*.method()`。单独的 `.` 只读取
`Arc` 自身的成员（`value.field` 是 E0623）。`value.as_ref()`
把整个载荷作为 `&T` 借出，用于 `&T` 参数（`Arc.as_ref(value)` 是通过类型写出的
同一个调用）。

### 复制

`Arc.clone(a)` 产生第二个句柄：它递增引用计数，并继续共享同一份底层值。与 Rust 一样，第二个句柄要显式写出：源值之后仍被使用的隐式拷贝是 E0901，其提示写出
`Arc.clone(a)`，句柄的最后一次使用会移动它。`Arc(T)` 对任何 `T` 都实现
`Clone`，它的克隆总是第二个句柄（`a.clone()` 是同一个调用）；值的深拷贝写作 `Arc.new(a.*.clone())`。

```yo
a := Arc.new(i32(42));
b := Arc.clone(a);
c := Arc.clone(b);

assert(a.* == b.*, "same shared value");
assert(b.* == c.*, "same shared value");
```

### 比较、排序和哈希

`Arc(T)` 按载荷实现 `Eq`、`Ord` 和 `Hash`，并像每个句柄一样实现 `Display` 和
`Debug`（[TRAITS.md](./TRAITS.md#解引用)）：两个句柄的载荷相等时 `a == b`
为真，无论它们指向同一个单元还是两个；`a.cmp(&b)` 就是载荷的 `cmp`；`Arc` 以它
持有的值作为 `HashMap` 或 `HashSet` 的键；`${a}` 打印载荷。

```yo
a := Arc.new(i32(42));
b := Arc.new(i32(42));
assert(a == b, "两个单元，载荷相等");
assert(a > Arc.new(i32(41)), "按载荷排序");
println(`${a}`); // 42
```

### 跨线程共享

```yo
{ Thread } :: import("std/thread");

shared := Arc.new(i32(42));

t := Thread(unit).spawn({ shared : Arc.clone(shared) }(io) => {
  assert(shared.* == i32(42), "thread sees shared value");
});

t.join();
assert(shared.* == i32(42), "main still sees shared value");
```

### 取出载荷与写时复制

`Arc` 的载荷通过句柄只能读取：安全代码中通过它的写入会被拒绝，共享修改需要通过 `Arc(Mutex(T))`、`Arc(RwLock(T))` 或原子类型进行。`Arc(RefCell(T))` 会被拒绝，因为 `RefCell` 永远不是 `Sync`。有三个入口可以证明句柄是唯一的，与 Rust 相同：

- **`Arc.try_unwrap(h)`** 消耗该句柄：若任何线程上都没有其他句柄，返回 `.Ok(payload)`（单元被释放），否则返回 `.Err(h)`。
- **`Arc.get_mut(&mut h)`** 在任何线程上都没有其他 `Arc` 或 `ArcWeak` 共享该单元时为 `.Some(&mut T)`，即指向单元内部的引用，否则为 `.None`；它从不克隆。即 Rust 的 `Arc::get_mut`。
- **`Arc.make_mut(&mut h)`**（`T <: Clone`）是被写入的载荷：共享的载荷会先被克隆到只有 `h` 持有的新单元中。若只有 `ArcWeak` 句柄共享该单元，载荷会不经克隆地移到一个新单元，之后这些 `ArcWeak` 升级为 `.None`。新单元与旧单元在同一个分配器中。

三者都在一个原子步骤中判定唯一性（Rust 的做法：把强计数从 1 比较并交换为 0），因此另一个线程上的 `ArcWeak.upgrade` 要么发生在它之前（句柄因而算作共享），要么发现单元已被占用并返回 `.None`。

```yo
a := Arc.new(i32(1));
mut(b) := Arc.clone(a);
Arc.make_mut(&mut b) = i32(2); // b 得到自己的单元
assert((a.* == i32(1)) && (b.* == i32(2)), "a is unchanged");
```

安全代码只能调用 `Arc.try_unwrap`：编译器把 `Arc.get_mut` 与 `Arc.make_mut` 视为可能通过原子对象写入的调用，在安全代码中拒绝它们。

## 如何选择

| 需求                       | 推荐工具                   |
| -------------------------- | -------------------------- |
| 共享一个现有值             | `Arc(T)`                   |
| 共享会被写入的状态         | `Arc(Mutex(T))`、原子类型  |
| 把 `Send` 值交给另一个线程 | 移动（spawn、`Channel`）   |

## 语义

- **原子引用计数**：`Arc` 使用原子递增/递减操作，`Arc.strong_count(&a)` 以原子加载读取计数
  （[SHARED_OWNERSHIP.md](./SHARED_OWNERSHIP.md#读取计数)）。
- **共享所有权**：`Arc.clone(a)` 共享底层分配；源值之后仍被使用的句柄隐式拷贝是 E0901。
- **借用解引用**：`.*` 提供对内部值的借用访问。
- **销毁行为**：最后一个引用被释放时，会先 drop 内部值，再释放分配。
- **闭包捕获**：捕获 `Arc` 的闭包会把句柄移动进去；调用方之后仍要读取时，闭包在捕获列表里取得自己的句柄：
  `{ a : Arc.clone(a) }(...) => ...`。

## 环

Yo 没有环回收器（[内存安全](MEMORY_SAFETY.md#引用环会泄漏)）。如果载荷直接或经由 `Mutex` 持有指回自身单元的 `Arc`，就会形成一个计数永远不会归零的环，这些单元会一直保持分配状态直到进程退出，与 Rust 中的情况相同：

```yo
{ Mutex } :: import("std/sync/mutex");

Node :: struct(id : i32, peer : Option(Arc(Mutex(Self))));

a := Arc.new(Mutex(Node).new(Node(id : i32(1), peer : .None)));
b := Arc.clone(a);
a.*.with_lock(v => {
  v.peer = .Some(Arc.clone(b)); // a -> mutex -> node -> a：这个单元永远不会被释放
});
```

在丢弃最后一个能到达环的句柄之前，清除一条回边（在锁内执行 `v.peer = .None`）即可打破环；或者让回边成为 `ArcWeak`（`peer : ArcWeak(Mutex(Self))`，用 `Arc.downgrade(&b)` 填入）：它不让载荷保持存活，单元会随最后一个 `Arc` 一起释放（[WEAK.md](./WEAK.md#arcweakt线程安全的形式)）。声明带 `report_at_exit : true` 的 `Tlsf` 或 `Debug` 堆可以看到泄漏的环：退出报告会统计仍然存活的块（[EXPLICIT_ALLOCATORS.md](./EXPLICIT_ALLOCATORS.md#调试泄漏报告)）。

## 相关文档

- `docs/zh-CN/PARALLELISM.md` —— 线程与线程池模型
