# 显式分配器

Yo 的每个值都有唯一的所有者，所有者消失时值被丢弃；共享的 `Rc` 或 `Arc` 单元随最后
一个句柄释放。**显式分配器**提供了另一个
相互独立的选择：对象的字节放在**哪里**。你可以把一次计算产生的所有对象放进一个
分配器，统计某个库的每一次分配，或者给一个子系统单独的内存预算，而对象的用法和释放
时机都不会改变。

本页分为两半。前一半讲如何使用分配器：放置一个值、放置一个容器、选择进程堆。从[编写自己的分配器](#编写自己的分配器)
开始的后一半讲如何编写分配器。

- [模型](#模型)
- [快速上手](#快速上手)
- [放置：`alloc` 参数](#放置alloc-参数)
- [容器](#容器)
- [何时使用显式分配器](#何时使用显式分配器)
- [std 的分配器：`std/heap`](#std-的分配器stdheap)
- [进程堆：`global_allocator`](#进程堆global_allocator)
- [线程与异步任务](#线程与异步任务)
- [编写自己的分配器](#编写自己的分配器)
- [底层 `Allocator` API](#底层-allocator-api)
- [单一类型的对象池：`MemoryPool`](#单一类型的对象池memorypool)
- [来源 arena：`Arena`](#来源-arenaarena)
- [调试：泄漏报告](#调试泄漏报告)
- [开销](#开销)
- [限制](#限制)

## 模型

**分配器决定放置位置，所有权决定生命周期。** 这是两件独立的事：

- 由显式分配器放置的对象，依然在所有者丢弃它时立刻释放，与其他对象完全一样。
  不会有任何东西在“分配器消失时”背着你被释放。
- 释放总是把内存块还给创建它的分配器。每个块在返回指针前面都带有一个所有者前缀
  （16 字节；块的对齐更大时取其对齐），所以即使在另一个线程释放，或者在创建它的代码早已返回之后释放，块
  也会回到正确的地方。不可能把块释放到错误的分配器里。

Yo 不检查的是分配器自身相对于它的块的生命周期：它的上下文和虚表必须比它分配出去的每个块
活得更久。`ctx` 指向的状态还必须比由它构造的每个 `Allocator` 值活得更久。`Allocator.from(&STATE)`
只接受在整个程序期间存活的状态，因此没有什么需要承诺；`Allocator.from_raw(p)` 接受裸指针，
承诺就由包住这个调用的 `unsafe(...)` 作出（见[编写自己的分配器](#编写自己的分配器)和
[MEMORY_SAFETY.md](./MEMORY_SAFETY.md#显式分配器)）。

**默认全局，放置靠参数。** 不带分配器参数的创建总是使用全局分配器。调用方无法设置
分配作用域：`ArrayList(i32).new()` 或 `Rc.new(v)` 这样的调用做什么，从不取决于它的调用方。
放到其他分配器中的每一次放置，都以一个参数的形式出现在创建处。

## 快速上手

`Allocator` 是一个值。`Allocator.global()` 是作为这种值的全局分配器，
[编写自己的分配器](#编写自己的分配器)给出了一个计数分配器；下面的代码对两者的放置
方式相同。`Allocator` 的方法在 `std/allocator` 中：没有导入其他 std 模块的程序要写
`import("std/allocator")` 才能使用 `Allocator.global()`。

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");

Point :: struct(x : i32, y : i32);

main :: (fn() -> unit)({
  a := Allocator.global();
  {
    // 一个单元，由它的 `alloc` 参数放在 `a` 中。
    p := Rc.new(Point(x : i32(3), y : i32(4)), alloc : .Some(a));
    // 一个列表，它的缓冲区及其每一次增长都在 `a` 中。
    mut(xs) := ArrayList(i32).new(alloc : .Some(a));
    xs.push(p.*.x);
    // 没有参数：全局分配器。
    mut(ys) := ArrayList(i32).new();
    ys.push(p.*.y);
    println(`${xs.len() + ys.len()}`); // 2
  };
  // `p` 和 `xs` 都已消失，它们的块已经回到 `a`。
});
export(main);
```

## 放置：`alloc` 参数

句柄构造函数 `Box.new`、`Rc.new` 和 `Arc.new`（写出类型时为 `Box(T).new`、`Rc(T).new`、
`Arc(T).new`）接受可选的 `alloc : Option(Allocator)`。`.Some(a)` 把单元放在 `a`
中；默认值 `.None` 把它放在全局分配器上。单元通过放置它的分配器释放，无论最后一个
句柄在哪个线程上被丢弃。Yo 不会把值自动包装成 `Option`，所以调用方要写
`.Some(...)`：

```yo
// `a` 是任意 `Allocator` 值。
b := Box.new(i32(1), alloc : .Some(a));
r := Rc.new(i32(2), alloc : .Some(a));
c := Arc.new(i32(3), alloc : .Some(a));
```

一个允许调用方放置其所创建对象的函数，声明同样带默认值的参数并把它传下去。
`Allocator`、`Option(Allocator)` 以及持有它的结构体都是不透明句柄，传递它们的调用
不需要 `unsafe(...)`：

```yo
{ ArrayList } :: import("std/collections/array-list");

Node :: struct(name : i32, kids : ArrayList(i32));
make_node :: (fn(name : i32, (alloc : Option(Allocator)) ?= .None) -> Rc(Node))(
  Rc.new(Node(name : name, kids : ArrayList(i32).new(alloc : alloc)), alloc : alloc)
);
```

程序中不带这种参数创建的一切都是全局的：

- trait 对象的 box（`dyn(Box.new(v, alloc : .Some(a)))` 放置一个拥有所有权的
  `Box(Dyn(...))`，`dyn(Rc.new(v, alloc : .Some(a)))` 放置一个共享的 `Rc(Dyn(...))`），
- 插值字符串（用 `StringBuilder.new(alloc : .Some(a))` 构建一个被放置的字符串），
- 闭包环境，
- `io.async` 任务的状态机（`io.spawn(f, alloc : .Some(a))` 放置被启动任务的块，
  `BoxFuture.new(f, alloc : .Some(a))` 放置装箱的 future），
- 运行时自身的簿记（事件循环结构、线程池）。

`Box.new`、`Rc.new` 和 `Arc.new` 都直接调用 `a` 的 `alloc`。单元会记住 `a`：
`Box.allocator(&b)`、`Rc.allocator(&h)` 和 `Arc.allocator(&h)` 返回它；对全局分配器上的
单元返回 `.None`。`Rc.make_mut` 和 `Arc.make_mut` 保持分配器不变：它们把句柄移到新单元
时，新单元放在旧单元所在的分配器中。

## 容器

可变容器的构造函数接受与 `Box.new`、`Rc.new`、`Arc.new` 相同的带默认值参数
`alloc : Option(Allocator)`。不带它时容器是全局的，建立在它们之上的类型（`String`、
插值）也一样：

| 容器            | 接受 `alloc` 的构造函数                          | 放置的副本     |
| --------------- | ------------------------------------------------ | -------------- |
| `ArrayList(T)`  | `new(alloc : …)`、`with_capacity(n, alloc : …)`  | `clone_in(a)`  |
| `HashMap(K, V)` | `new(alloc : …)`、`with_capacity(n, alloc : …)`  | `clone_in(a)`  |
| `HashSet(T)`    | `new(alloc : …)`、`with_capacity(n, alloc : …)`  |                |
| `Deque(T)`      | `new(alloc : …)`、`with_capacity(n, alloc : …)`  |                |
| `StringBuilder` | `new(alloc : …)`、`with_capacity(n, alloc : …)`  | `clone_in(a)`  |
| `String`        |                                                  | `clone_in(a)`  |

```yo
{ ArrayList } :: import("std/collections/array-list");

main :: (fn() -> unit)({
  a := Allocator.global(); // 任意 `Allocator` 值
  mut(xs) := ArrayList(i32).with_capacity(usize(8), alloc : .Some(a));
  xs.push(i32(1));
  mut(ys) := xs.clone_in(Allocator.global()); // 显式放置的副本
  ys.push(i32(2));
});
export(main);
```

容器会记住它的分配器。缓冲区的每一次增长、收缩和最终释放，都回到创建它时的分配器。
`xs.allocator()` 返回这个分配器；对使用全局分配器的容器返回 `.None`。`clone()` 的
结果放在源值所在的位置：显式分配器中的列表、映射或 `String` 的克隆仍在同一个分配器
中，全局容器的克隆是全局的。`clone_in(a)` 则把副本的缓冲区放在 `a` 中，无论源值在
哪里；被复制的元素放在它们自己的 `clone` 所放的位置。

被放置的容器在构造时就分配一次（`ArrayList`、`Deque` 和 `StringBuilder` 分配一个只
含所有者前缀的块，`HashMap` 分配它的 16 个桶），因为容器靠缓冲区记住分配器。全局的
`new()` 在第一次插入之前不分配任何内存。

容器自身的大小不变：分配器记录在缓冲区的所有者前缀里，只用一个已有字段中的一位来
标记。

## 何时使用显式分配器

分配器改变的是字节**从哪里来**，而不是内存管理工作的多少：每一次丢弃和每一次释放
仍然会发生。它真正带来的是：

- **统计。** 计数分配器显示一个库、一个子系统或一个测试分配了什么，以及是否全部
  归还。
- **预算。** 分配器可以返回 `.None` 拒绝一次请求；容器的 `try_` 操作把它报告为
  `AllocError.OutOfMemory`。
- **局部性。** 从一块区域分配的分配器让一段工作的对象挨在一起。

它不是通用的提速手段：通用堆的快速路径已经很快，在期待提速之前先
测量。

| 你想要 | 使用 |
| --- | --- |
| 整个程序换一个堆 | `global_allocator :: …`（[进程堆](#进程堆global_allocator)） |
| 一轮工作的内存由下一轮复用 | `ArenaAllocator`；普通值可用由借用检查器检查的 `Arena` |
| 一段工作完全不用堆 | 建立在数组上的 `FixedBufferAllocator` |
| 先用一小块缓冲区，其余用堆 | `StackFallbackAllocator` |
| 在固定区域内长期运行的工作负载 | `TlsfAllocator`，或用于整个程序的 `Tlsf` |
| 测试内存耗尽时的行为 | `FailingAllocator` |
| 看到每一次分配 | `LoggingAllocator` |
| libc 堆的块，或整页内存 | `CAllocator`、`PageAllocator` |
| 经由裸指针使用的大量同类型元素 | `MemoryPool(T)` |
| 其他 | [自己编写](#编写自己的分配器) |

## std 的分配器：`std/heap`

`std/heap` 收录基于 `Allocator` 接口实现的分配器，每个分配器一个模块。

### `FixedBufferAllocator`（`std/heap/fixed-buffer`）

在你借给它的缓冲区上分配的 bump 分配器，缓冲区在它的整个生命周期内都被借出：

```yo
{ FixedBufferAllocator } :: import("std/heap/fixed-buffer");
{ ArrayList } :: import("std/collections/array-list");
{ println } :: import("std/fmt");

main :: (fn() -> unit)({
  mut(buf) := Array(u8, 4096).fill(u8(0));
  fba := FixedBufferAllocator.new(&mut buf.*); // `buf` 一直借给 `fba`，直到 `fba` 被丢弃
  {
    mut(xs) := ArrayList(i32).new(alloc : .Some(fba.allocator()));
    xs.push(i32(1));
    b := Box.new(i32(2), alloc : .Some(fba.allocator()));
    println(`${fba.live_blocks()} blocks, ${fba.used_bytes()} of ${fba.capacity()} bytes, ${xs.len() + usize(b.*)}`);
  };
  println(`${fba.live_blocks()} blocks after the scope`); // 0
});
export(main);
```

| 成员 | 作用 |
| --- | --- |
| `FixedBufferAllocator.new(buf : &mut [u8]) -> Self` | 在 `buf` 上的分配器。`&mut buf.*` 借出一个 `Array(u8, N)`。 |
| `allocator(self : &Self) -> Allocator` | 作为 `alloc : .Some(a)` 传入的值。它的副本可以去任何地方，包括其他线程。 |
| `capacity`、`used_bytes`、`live_blocks`（`self : &Self`） | 缓冲区长度；已使用的字节（包括所有者前缀和对齐填充）；已放置且尚未释放的块数。 |
| `reset(self : &mut Self)` | 回到空缓冲区。之前构造的 `Allocator` 值仍然有效。 |

- **缓冲区在分配器的整个生命周期内被借出。** 在句柄被丢弃之前，缓冲区不能被读、写或移动（E0911），
  句柄也不能比缓冲区活得更久：返回它（E0912）、存入外层绑定（E0911）、存入 `Rc`、模块级绑定或线程的捕获（E0909）
  都是编译错误。句柄本身可以移动。
- **块先于分配器释放。** 分配器统计自己的块。在仍有块存活时丢弃它会 panic，`reset` 也一样：

  ```text
  FixedBufferAllocator dropped while blocks placed in it are live (live blocks: 1, bytes: 32). Release every block before the allocator is dropped.
  ```

  从拥有分配器的函数中返回一个容器，会以这种方式结束。
- **比分配器活得更久的 `Allocator` 值会 panic。** 这个值通过票据而不是地址指向分配器。分配器被丢弃之后，通过它分配会
  panic（`allocation through a FixedBufferAllocator that was dropped: this Allocator value outlived the
  allocator it came from`），即使之后的分配器复用了同一个槽位；路由到它的 `realloc` 或 `free` 同样会 panic。
- **bump 分配。** 每个块占用接下来满足对齐的字节。释放最近的块会归还它的字节；释放其他块在 `reset`
  之前不会归还任何字节。块前面的对齐填充直到 `reset` 前一直占用，所以一个块是最近的块，当且仅当
  它结束在 `used_bytes()` 处。最近的块原地增长；其他块增长时会移动。缓冲区满时分配器返回 `.None`：被放置的
  `Box.new` 随即以内存不足 panic，容器的 `try_` 操作报告 `AllocError.OutOfMemory`。
- **线程安全。** 每个操作都会获取分配器的锁，所以块可以在其他线程上释放，多个线程也可以通过同一个
  `Allocator` 的副本分配。

### `StackFallbackAllocator`（`std/heap/stack-fallback`）

在你借给它的缓冲区上分配的 bump 分配器，缓冲区放不下的请求交给一个后备分配器：
一个作用域里的小块分配来自缓冲区，其余来自后备分配器。

```yo
{ StackFallbackAllocator } :: import("std/heap/stack-fallback");
{ ArrayList } :: import("std/collections/array-list");
{ println } :: import("std/fmt");

main :: (fn() -> unit)({
  mut(buf) := Array(u8, 1024).fill(u8(0)); // `buf` 一直借给 `sfa`，直到 `sfa` 被丢弃
  sfa := StackFallbackAllocator.new(&mut buf.*, Allocator.global());
  {
    mut(xs) := ArrayList(i32).new(alloc : .Some(sfa.allocator()));
    xs.push(i32(1));
    big := Box.new(Array(u8, 4096).fill(u8(0)), alloc : .Some(sfa.allocator())); // 比缓冲区还大
    println(`${sfa.live_blocks()} blocks, ${sfa.used_bytes()} bytes of the buffer`); // 2 个块，缓冲区用了 32 字节
  };
  println(`${sfa.live_blocks()} blocks after the scope`); // 0
});
export(main);
```

| 成员 | 作用 |
| --- | --- |
| `StackFallbackAllocator.new(buf : &mut [u8], fallback : Allocator) -> Self` | 在 `buf` 上的分配器，`buf` 放不下的请求取自 `fallback`。 |
| `allocator(self : &Self) -> Allocator` | 作为 `alloc : .Some(a)` 传入的值。 |
| `capacity`、`used_bytes`、`live_blocks`（`self : &Self`） | 缓冲区长度；缓冲区中已使用的字节；已放置且尚未释放的块数，无论来自缓冲区还是后备分配器。 |
| `reset(self : &mut Self)` | 回到空缓冲区。之前构造的 `Allocator` 值仍然有效。 |

- **缓冲区在分配器的整个生命周期内被借出**，规则与 `FixedBufferAllocator` 相同
  （E0911、E0912、E0909）。
- **每个块都属于这个分配器**，无论由两者中的哪一个提供：它在这里释放，也在这里计数。
  从拥有分配器的函数中返回一个容器，结局与 `FixedBufferAllocator` 相同，即使容器的块
  来自后备分配器：

  ```text
  StackFallbackAllocator dropped while blocks placed in it are live (live blocks: 1, bytes: 32). Release every block before the allocator is dropped.
  ```

- **在缓冲区内是 bump 分配**，与 `FixedBufferAllocator` 相同：最近的缓冲区块归还它的
  字节，并原地增长或缩小；其他缓冲区块增长时会移动，移到缓冲区或后备分配器。后备
  分配器提供的块由后备分配器调整大小。
- **过期的 `Allocator` 值会 panic**，与 `FixedBufferAllocator` 相同
  （`allocation through a StackFallbackAllocator that was dropped: ...`）。
- **线程安全。** 后备分配器在分配器的锁内被调用。

### `ArenaAllocator`（`std/heap/arena`）

在内存块（chunk）上分配的 bump 分配器，内存块取自后备分配器：它向后备分配器要一个块，
从中切出各个分配块，放不下时再要一个大一半的新块。`reset` 让下一轮工作从上一轮留下
的块中分配。

```yo
{ ArenaAllocator, ResetMode } :: import("std/heap/arena");
{ ArrayList } :: import("std/collections/array-list");
{ println } :: import("std/fmt");

main :: (fn() -> unit)({
  mut(arena) := ArenaAllocator.new(Allocator.global()); // chunks come from the global allocator
  mut(round) := i32(0);
  while(round < i32(3), {
    {
      mut(xs) := ArrayList(i64).new(alloc : .Some(arena.allocator()));
      mut(i) := i64(0);
      while(i < i64(1000), {
        xs.push(i);
        i = (i + i64(1));
      });
      println(`round ${round}: ${xs.len()} items, ${arena.capacity()} bytes of chunks`); // 19456 bytes in every round
    };
    _ := arena.reset(ResetMode.RetainCapacity); // keep one chunk as large as all of them
    round = (round + i32(1));
  });
});
export(main);
```

| 成员 | 作用 |
| --- | --- |
| `ArenaAllocator.new(backing : Allocator) -> Self` | 一个空的 arena，从 `backing` 取得内存块。第一次分配之前不会申请任何块。 |
| `allocator(self : &Self) -> Allocator` | 作为 `alloc : .Some(a)` 传入的值。 |
| `capacity`、`live_blocks`（`self : &Self`） | 所有内存块的字节数（含块头）；已放置且尚未释放的分配块数。 |
| `reset(self : &mut Self, mode : ResetMode) -> bool` | 回到空 arena。`ResetMode.FreeAll` 归还所有块；`RetainCapacity` 保留一个与所有块总和一样大的块；`RetainWithLimit(limit : n)` 最多保留 `n` 字节。后备分配器无法创建保留块时返回 `false`，此时最新的块原样保留。之前创建的 `Allocator` 值仍然有效。 |

- **分配块先于 arena 释放。** 放在这里的分配块可能属于程序中任何地方的所有者，因此在
  仍有存活分配块时丢弃 arena 或调用 `reset` 会 panic，而不是归还其下的内存块：

  ```text
  ArenaAllocator dropped while blocks placed in it are live (live blocks: 1, bytes: 32). Release every block before the allocator is dropped.
  ```

- **bump 分配。** 最近的分配块释放时归还其字节，并在所在块有空间时原地增长或缩小；其他
  分配块增长时会移动。丢弃 arena 时，所有内存块都归还给后备分配器。
- **过期的 `Allocator` 值会 panic**，与 `FixedBufferAllocator` 相同
  （`allocation through an ArenaAllocator that was dropped: ...`）。
- **arena 不借用缓冲区**，因此与 `FixedBufferAllocator` 不同，句柄可以被返回、存储
  或发送到其他线程。
- **线程安全。** 后备分配器在 arena 的锁内被调用。
- **需要编译器检查值的生命周期时**，请改用来源 arena（[来源 arena：`Arena`](#来源-arenaarena)）。

### `TlsfAllocator`（`std/heap/tlsf`）

基于你借给它的缓冲区的通用分配器：分配块可以按任意顺序释放，每个被释放的块会与相邻的
空闲块合并，`alloc`、`free` 和原地 `realloc` 都是常数时间（两级分离适配算法 TLSF）。
适用于必须在固定区域内长期运行的工作负载。

```yo
{ TlsfAllocator } :: import("std/heap/tlsf");
{ ArrayList } :: import("std/collections/array-list");
{ println } :: import("std/fmt");

main :: (fn() -> unit)({
  mut(buf) := Array(u8, 65536).fill(u8(0)); // `buf` is lent until `tlsf` is dropped
  tlsf := TlsfAllocator.new(&mut buf.*);
  mut(round) := i32(0);
  while(round < i32(100), {
    mut(xs) := ArrayList(i64).new(alloc : .Some(tlsf.allocator()));
    mut(i) := i64(0);
    while(i < i64(500), {
      xs.push(i);
      i = (i + i64(1));
    });
    round = (round + i32(1));
  });
  println(`${tlsf.live_blocks()} blocks live, peak ${tlsf.peak_bytes()} bytes of ${tlsf.capacity()}`); // 0 blocks live, peak 4128 bytes of 65520
});
export(main);
```

| 成员 | 作用 |
| --- | --- |
| `TlsfAllocator.new(buf : &mut [u8]) -> Self` | 基于 `buf` 的分配器。其中约 8.5 KiB 用于控制块；更小的缓冲区不提供任何分配。 |
| `allocator(self : &Self) -> Allocator` | 作为 `alloc : .Some(a)` 传入的值。 |
| `capacity`、`used_bytes`、`peak_bytes`、`live_blocks`（`self : &Self`） | 堆使用的缓冲区字节数；存活分配块的字节数（含块头）；它曾达到的最大值；已放置且尚未释放的分配块数。 |

- **缓冲区在分配器的整个生命周期内被借出**，规则与 `FixedBufferAllocator` 相同（E0911、
  E0912、E0909）；仍有存活分配块时丢弃分配器同样会 panic。
- **耗尽时分配器返回 `.None`**；放置的 `Box.new` 随后以内存不足 panic。大小类只覆盖到
  4 GiB 减 17 字节，更大的缓冲区只使用到这个大小。
- **过期的 `Allocator` 值会 panic**，与 `FixedBufferAllocator` 相同。
- **线程安全。** 每个操作都持有分配器的锁。

### `FailingAllocator`（`std/heap/failing`）

包在另一个分配器外层的分配器，从指定的那一次调用起拒绝请求，用于测试内存不足的
路径：

```yo
{ FailingAllocator } :: import("std/heap/failing");
{ ArrayList } :: import("std/collections/array-list");
{ println } :: import("std/fmt");

main :: (fn() -> unit)({
  failing := FailingAllocator.new(Allocator.global(), usize(1)); // 每种调用的第 1 次失败
  mut(xs) := ArrayList(i32).new(alloc : .Some(failing.allocator()));
  mut(i) := i32(0);
  while(i < i32(5), {
    match(
      xs.try_push(i),
      .Ok(_) => println("pushed"),
      .Err(_) => println("out of memory")
    );
    i = (i + i32(1));
  }); // pushed 四次；第五次需要第二个缓冲区，即第 1 次重新分配
});
export(main);
```

| 成员 | 作用 |
| --- | --- |
| `FailingAllocator.new(child : Allocator, fail_index : usize) -> Self` | 在 `child` 上的分配器，序号为 `fail_index` 的那次调用被拒绝。 |
| `allocator(self : &Self) -> Allocator` | 作为 `alloc : .Some(a)` 传入的值。 |
| `has_induced_failure(self : &Self) -> bool` | 是否已有调用被拒绝。 |
| `live_blocks(self : &Self) -> usize` | 通过这个分配器放置且尚未释放的块数。 |

- **一个失败序号，两个计数器。** `alloc` 和 `realloc` 分别从 0 开始计数。序号等于
  `fail_index` 的那次调用被拒绝，该类之后的所有调用也一样：分配器返回 `.None`，容器的
  `try_` 操作把它报告为 `AllocError.OutOfMemory`，被放置的 `Box.new` 则 panic。`free`
  永远不会被拒绝。
- **块先于分配器释放**，**过期的 `Allocator` 值会 panic**，与 `FixedBufferAllocator`
  相同。
- **线程安全。**

### `LoggingAllocator`（`std/heap/logging`）

包在另一个分配器外层的分配器，每次调用向日志写一行：

```yo
{ LoggingAllocator } :: import("std/heap/logging");
log :: import("std/log");

main :: (fn() -> unit)({
  log.set_level(log.Level.Debug); // 默认的过滤级别 Info 会丢掉 Debug 行
  logging := LoggingAllocator.new(Allocator.global(), log.Level.Debug);
  {
    b := Box.new(i32(7), alloc : .Some(logging.allocator()));
    drop(b);
  };
});
export(main);
// 写到 stderr：
// [DEBUG] [heap] alloc 20 bytes, alignment 16
// [DEBUG] [heap] free 20 bytes, alignment 16
```

| 成员 | 作用 |
| --- | --- |
| `LoggingAllocator.new(child : Allocator, level : log.Level) -> Self` | 在 `child` 上的分配器，它的调用以 `level` 级别写入日志。 |
| `allocator(self : &Self) -> Allocator` | 作为 `alloc : .Some(a)` 传入的值。 |

- **日志行经由 `std/log`**，target 为 `heap`：日志的级别过滤、输出和 sink 都起作用。
  `new` 的 `level` 是这个分配器每一行写入的级别。
- **一行写明调用和原始块**：`alloc`、`realloc` 或 `free`，以及向子分配器请求的大小和
  对齐，含所有者前缀。被拒绝的调用那一行以 `: refused` 结尾。
- **块先于分配器释放**，**过期的 `Allocator` 值会 panic**，与 `FixedBufferAllocator`
  相同。
- **线程安全。** 日志行在分配器的锁释放之后写入。日志 sink 可以释放在这个分配器里
  放置的块，但不能释放在另一个 `LoggingAllocator` 之下的 `LoggingAllocator` 里放置的
  块：下层的那个在上层持有锁时写它的日志行，并等待 sink。

### `CAllocator`（`std/heap/system`）

C 库自己的堆（`malloc`、`realloc`、`free`），作为一个 `Allocator` 值：

```yo
{ CAllocator } :: import("std/heap/system");

main :: (fn() -> unit)({
  a := CAllocator.allocator();
  b := Box.new(i32(7), alloc : .Some(a)); // C 库堆上的一个单元
  drop(b); // b 在此结束，它的块还给 `a`
});
export(main);
```

- **无论全局分配器是什么，都是 libc。** 在声明了 `Tlsf` 的根模块下，全局分配器是一块
  大小在构建时固定的区域，`CAllocator` 把块放置在区域之外。在 `Mimalloc` 下它把块放进
  libc 的堆，而不是 mimalloc 的堆。
- **块带所有者前缀**，与所有 `Allocator` 块一样：交出的指针不是 libc 分配的那个。C 库
  自己会 `free` 的缓冲区，或它 `malloc` 出来的缓冲区，直接用 `std/libc` 的 `malloc` 和
  `free` 交换。
- **没有状态。** 没有什么能比它活得更久，也不统计块。
- **线程安全。**

### `PageAllocator`（`std/heap/page`）

来自操作系统的整页虚拟内存，每次分配和释放各一次系统调用：

```yo
{ PageAllocator } :: import("std/heap/page");

main :: (fn() -> unit)({
  a := PageAllocator.allocator();
  b := Box.new(i32(7), alloc : .Some(a)); // 独占一页
  drop(b); // b 在此结束，它的块还给 `a`
});
export(main);
```

- **一个块是若干整页。** 一次分配映射所有者前缀加上向上取整到页大小（`std/sys/pages` 的
  `page_size()`）的大小；一次释放解除映射。期间什么都不复用，所以它是 `std/heap` 里
  最慢的分配器，也是立即把内存还给系统的那个。一个被放置的 `Box.new` 占一页。
- **按请求页对齐。** 请求 `align = page_size()` 的块是页对齐的；高于页大小的对齐用
  更多的页来满足。
- **调整大小**：仍在块的页内则原地进行；增长在 Linux 上靠 `mremap` 移动，在其他平台
  上靠复制；缩小会释放上方的页。
- **没有状态**，且**线程安全**：没有两个块共用一页。
- **wasm 上没有。** 在 wasm 上导入这个模块是编译错误：两个 wasm 目标都有一个 C 库
  堆，在它旁边再放一个是不安全的。

## 进程堆：`global_allocator`

每个不带 `alloc` 参数创建的块都来自**全局分配器**，即进程堆。根模块（传给
`yo compile` 的文件，或 `build.yo` 中 `root` 指定的文件）把 `global_allocator`
绑定到一个类型实现了 `GlobalAlloc`（`std/heap`）的值，以此选择它：

```yo
{ println } :: import("std/fmt");
{ System } :: import("std/heap/system");

global_allocator :: System; // the C library's heap

main :: (fn() -> unit)({
  s := `${i32(6) * i32(7)}`;
  println(&s);
});
export(main);
```

没有声明时，堆是 C 库的堆，即 `System` 所指的那个。请写 `::`：`global_allocator := v`
只是普通的模块级绑定，不会选择任何堆。

- **这个值就是分配器的状态。** 编译器在任何代码运行之前把它作为静态变量
  `__yo_global_allocator` 输出一次：运行时和模块级初始化器都通过它分配。因此它必须
  在编译期已知、不含堆值，其中的指针必须是空指针、函数或 `::` 常量的 `addr_of`
  （E0961）。需要在运行时设置的状态（区域的头、映射）以“尚未设置”的形式存放，由第一次
  调用在分配器自己的一次性协议下完成设置。持有指针的字段请用以 `_` 开头的名字，否则 impl
  中的 `unsafe(...)` 是 E1003。
- **`addr_of(global_allocator)` 就是正在运行的静态变量。** 按值读取
  `global_allocator` 是 E0963：那会复制它声明时的状态。
- **只有根模块能声明它**（在被导入的模块或库构建中是 E0960：库的块总是来自 C 库的
  堆），且只能绑定 `GlobalAlloc` 类型（E0962）。测试文件是其测试二进制的根，所以也可以
  声明；`yo test --allocator debug` 会用泄漏与释放后使用检查包裹所声明的堆。
- **链接 Yo 库的程序使用 `System`。** 库返回的块来自 C 库的堆，所以声明了其他堆、又
  链接了 Yo 库（`build.yo` 中的 `exe.link(lib)`）的根模块会构建失败，并指出该库
  （E0966）。以源码形式导入的代码在程序自己的堆上分配，没有这个限制。
- **调用是直接的。** 生成代码使用的六个 C 入口点直接在静态变量上调用该类型的三个
  方法，中间没有表。

`GlobalAlloc` 是 C 库的分配函数族，带对齐参数，`free` 不带大小：

```yo ignore
GlobalAlloc :: trait(
  alloc : (fn(state : *Self, size : usize, align : usize) -> ?*void),
  realloc : (fn(state : *Self, ptr : ?*void, new_size : usize, align : usize) -> ?*void),
  free : (fn(state : *Self, ptr : ?*void, align : usize) -> unit)
);
```

- **`state : *Self` 就是静态变量本身。** 所有线程同时通过它调用，所以状态要原子地
  修改（`std/libc/stdatomic` 的内联原子类型，如 `atomic_size_t`），或在分配器自己的
  锁下修改。
- **`alloc` 和 `realloc` 失败时返回 `.None`**，从不 panic；调用方报告失败并中止。
  结果按 `max(align, 16)` 对齐；`realloc` 保留两个大小中较小者的内容，失败时不改动
  原块；`free(.None)` 什么也不做。
- **方法从不通过全局分配器分配**：不用容器、`String`、插值或 `Rc`。在 `Debug`
  （[下文](#debugstdheapdebug)）和 `yo test --allocator debug` 下这样的调用会以
  "the global allocator allocated through itself" 中止；否则它会无限递归。

一个在 C 库堆之上统计存活块数的堆：

```yo
{ println } :: import("std/fmt");
{ GlobalAlloc } :: import("std/heap");
{ System, SystemAlloc } :: import("std/heap/system");
{
  atomic_size_t,
  memory_order_relaxed,
  atomic_load_size_t,
  atomic_fetch_add_size_t,
  atomic_fetch_sub_size_t
} :: import("std/libc/stdatomic");

LiveCount :: struct(blocks : atomic_size_t);
impl(
  LiveCount,
  GlobalAlloc(
    alloc : (fn(state : *Self, size : usize, align : usize) -> ?*void)({
      block := SystemAlloc.alloc(unsafe(addr_of(System)), size, align);
      if(block.is_some(), {
        _old := unsafe(atomic_fetch_add_size_t(addr_of(state.*.blocks), usize(1), memory_order_relaxed));
      });
      block
    }),
    realloc : (fn(state : *Self, ptr : ?*void, new_size : usize, align : usize) -> ?*void)({
      grown := SystemAlloc.realloc(unsafe(addr_of(System)), ptr, new_size, align);
      // 对 `.None` 做 `realloc` 就是 `alloc`。
      if(ptr.is_none() && grown.is_some(), {
        _old := unsafe(atomic_fetch_add_size_t(addr_of(state.*.blocks), usize(1), memory_order_relaxed));
      });
      grown
    }),
    free : (fn(state : *Self, ptr : ?*void, align : usize) -> unit)({
      if(ptr.is_some(), {
        _old := unsafe(atomic_fetch_sub_size_t(addr_of(state.*.blocks), usize(1), memory_order_relaxed));
      });
      SystemAlloc.free(unsafe(addr_of(System)), ptr, align);
    })
  ),
  live : (fn(state : *Self) -> usize)(unsafe(atomic_load_size_t(addr_of(state.*.blocks), memory_order_relaxed)))
);

global_allocator :: LiveCount(blocks : atomic_size_t(usize(0)));

main :: (fn() -> unit)({
  before := unsafe(LiveCount.live(addr_of(global_allocator)));
  {
    s := `${i32(6) * i32(7)}`;
    drop(s);
  };
  after := unsafe(LiveCount.live(addr_of(global_allocator)));
  println(`balanced: ${before == after}`);
});
export(main);
```

在 `yo test --allocator debug` 下，这样的堆会看到跟踪器自己的块，而且块被释放后计数
不会回落：跟踪器把释放的块留在隔离区里，以便发现释放后写入。

std 提供四个全局分配器：`System`（`std/heap/system`，C 库的堆）、`Mimalloc`
（`std/heap/mimalloc`，随编译器分发的 mimalloc）、`Tlsf`（`std/heap/tlsf`，一块静态
区域）和 `Debug`（`std/heap/debug`，在另一个堆之上做检查）。导入 `std/heap/mimalloc`
会把 mimalloc 链接进程序；它在 wasm 目标上不可用。根模块可以用 `std/process` 的
`platform` 上的编译期 `cond` 按目标选择堆，并只在使用某个模块的分支里导入它，这样
其他目标就不会链接它：

```yo
{ println } :: import("std/fmt");
{ platform, Platform } :: import("std/process");

global_allocator :: cond(
  (platform == Platform.Linux) => {
    { Mimalloc } :: import("std/heap/mimalloc");
    Mimalloc
  },
  true => {
    { System } :: import("std/heap/system");
    System
  }
);

main :: (fn() -> unit)({
  s := `${i32(6) * i32(7)}`;
  println(&s);
});
export(main);
```

在模块顶层写 `link_bundled("mimalloc")`（`std/heap/mimalloc` 就是这样做的），会把
随编译器分发的 mimalloc（源文件、包含目录和宏定义）链接进每个导入该模块的程序。
其他名字，或在 wasm 目标上使用 mimalloc，是 E0965。

### `Tlsf`（`std/heap/tlsf`）

[`TlsfAllocator`](#tlsfallocatorstdheaptlsf) 的 TLSF 堆作为进程堆，建立在根模块拥有的
一块区域上：

```yo
{ println } :: import("std/fmt");
{ Tlsf, TlsfAlloc } :: import("std/heap/tlsf");

HEAP_BYTES :: (usize(256) * usize(1024));
_HEAP :: Array(u8, HEAP_BYTES).comptime_fill(u8(0));
global_allocator :: unsafe(Tlsf(addr_of(_HEAP), report_at_exit : true));

main :: (fn() -> unit)({
  s := `${i32(6) * i32(7)}`;
  println(&s);
  n := unsafe(TlsfAlloc(HEAP_BYTES).live_blocks(addr_of(global_allocator)));
  println(`live: ${n} blocks`);
});
export(main);
```

- **区域是静态变量。** `_HEAP` 是一个用零填充的 `::` 数组，所以它落在程序的零初始化
  数据中，不需要 `malloc`、映射或启动时的调用；堆在第一次分配时设置控制块。取它的地址
  要写在 `unsafe(...)` 里。
- **大小在编译期检查**：64 KiB（65,536 字节）到 4 GiB 减 17 字节（4,294,967,279），
  对所有目标都一样。
- **耗尽是普通的、可复现的事件。** 区域无法满足的分配会带着一条消息结束程序
  （`out of memory: requested N bytes`，或容器自己的消息），容器的 `try_` 操作则把它报告出来，
  所以小区域可以检验程序在极限处的行为。
- **计数：** `TlsfAlloc(N)` 上的 `live_blocks`、`live_bytes`、`peak_bytes`、
  `allocations`、`capacity` 和 `report`，通过 `addr_of(global_allocator)` 读取。
  `report_at_exit : true` 时，进程退出时报告行写到 stderr：
  `heap: peak 12.3 KiB of 256.0 KiB, 41 allocations, live at exit: 2 blocks / 96 bytes`。
  这一行由 `atexit` 处理函数打印，而 `wasm32-unknown-emscripten` 程序不会运行它：
  在那里请在 `main` 结尾调用 `report`。
- **线程安全**：每次调用都持有堆的锁。释放区域之外的指针会带着消息中止，重复释放也会，
  包括已与空闲邻块合并的分配块。检查读取的是分配块的块头，所以一旦后来的分配重用了那块
  内存，对旧指针的第二次释放就无法与存活分配块区分，不会被检测到。
- **大区域会增加编译时间。** 编译器把数组作为常量构建并写入输出：使用 `--backend c` 时，编译和
  C 编译的时间与内存都随区域增长。几 MiB 的区域代价很小；需要大堆
  时请使用 `System` 或 `Mimalloc`。

### `Debug`（`std/heap/debug`）

在任意全局分配器之上做检查和计数：

```yo
{ println } :: import("std/fmt");
{ Debug, DebugAlloc } :: import("std/heap/debug");
{ System, SystemAlloc } :: import("std/heap/system");

global_allocator :: Debug(System, report_at_exit : true);

main :: (fn() -> unit)({
  before := unsafe(DebugAlloc(SystemAlloc).live_blocks(addr_of(global_allocator)));
  {
    s := `${i32(6) * i32(7)}`;
    println(&s);
  };
  after := unsafe(DebugAlloc(SystemAlloc).live_blocks(addr_of(global_allocator)));
  println(`balanced: ${before == after}`);
});
export(main);
```

- **每个块都被检查。** 载荷之前的头部记录它的大小、对齐和一个校验字。新块填充 `0xAA`，
  释放的块填充 `0xDD`。重复释放的块以 `heap.Debug: a block was freed twice` 中止，堆从未
  交出的指针以 `heap.Debug: free of a pointer it never handed out` 中止。检查读取的是头部，
  所以指向未映射内存的指针，或后备堆已经复用了其内存的块，可能在打印消息之前就出错。
- **它只计数，从不判定。** `live_blocks`、`live_bytes`（请求的字节数）、`peak_bytes`、
  `allocations` 和 `report` 读取计数；`report_at_exit : true` 时，退出时报告行写到
  stderr：`heap: peak 1.2 KiB, 15 allocations, live at exit: 2 blocks / 64 bytes`。它从不
  把块称为泄漏，也从不改变退出状态：模块全局变量从不释放，只有编译器知道它们持有哪些块。
  程序像上例那样比较一个作用域前后的计数；`yo test --allocator debug` 才是泄漏检查。
- **它可以检查你自己的堆。** 当 `MyHeap` 的某个方法通过全局分配器分配时，
  `Debug(MyHeap(...), report_at_exit : false)` 会以 "the global allocator allocated
  through itself" 中止。

## 线程与异步任务

`Allocator` 是两个字长的值，且是 `Send`，所以只要它自己的回调是线程安全的，一个
分配器就可以服务多个线程。把 `Allocator` 值传进线程，在那里放置：

```yo
{ println } :: import("std/fmt");
{ Thread } :: import("std/thread");

Point :: struct(x : i32, y : i32);

main :: (fn() -> unit)({
  a := Allocator.global(); // 任意 `Allocator`：它是 `Send`
  t := Thread(i32).spawn(io => {
    p := Rc.new(Point(x : i32(1), y : i32(2)), alloc : .Some(a));
    p.*.x + p.*.y
  });
  println(`${t.join()}`);
});
export(main);
```

**任务默认是全局的，除非启动时放置它。** `io.async` 任务的状态机位于全局分配器上；
`io.spawn(f, alloc : .Some(a))` 改为从 `a` 为尚未启动的 future 取得任务块，并在任务释放时把它
还给 `a`。任务创建的对象由它们自己的创建处决定放置，与其他地方一样。

## 编写自己的分配器

从这里开始，本页面向实现分配器的代码，它们使用裸指针与 `unsafe(...)`。`Allocator` 是两个字：一个上下文指针和一张包含三个函数的表。这两者都不需要手写：
在分配器的状态类型上实现 `AllocOps`（来自 `std/allocator`），再由一个入口函数构造出这个值：

```yo ignore
AllocOps :: trait(
  alloc : (fn(state : *Self, size : usize, align : usize) -> ?*void),
  realloc : (fn(state : *Self, ptr : ?*void, old_size : usize, new_size : usize, align : usize) -> ?*void),
  free : (fn(state : *Self, ptr : ?*void, size : usize, align : usize) -> unit)
);
```

这是接口第 2 版，即 Zig 的 `std.mem.Allocator` 的调用方式。约定：

- `alloc(state, size, align)` 返回至少 `size` 字节、按 `align` 对齐的块，或 `.None`。
  `align` 是 2 的幂，至少为 16。
- `realloc(state, ptr, old_size, new_size, align)` 调整由该分配器的 `alloc` 以
  `old_size` 字节、`align` 对齐返回的块的大小，保留前 `min(old_size, new_size)` 个
  字节。返回 `.None` 时原块保持不变，仍归调用方所有。
- `free(state, ptr, size, align)` 释放这样的块。`size` 和 `align` 就是该块分配（或最后
  一次重新分配）时的值，所以按尺寸分级的分配器（例如内存池）不需要自己的块头。
- 块可能在另一个线程上被释放（在那里丢弃的 `Arc`），所以被多个线程共享的分配器
  要让它的 `free` 线程安全。
- 这些调用可以分配内存：不带 `alloc` 参数的创建无论在哪里运行都使用全局分配器，因此
  不会再次调用你的分配器。你交出去的块请从 `GlobalAllocator` 或你自己持有的缓冲区获取，
  如下面的示例所示。

有两个入口：

| 调用 | 接受 | 检查 |
| --- | --- | --- |
| `Allocator.from(&STATE)` | 类型为 `Sync` 的模块级绑定（`::`，或不带 `mut` 的 `:=`） | 编译器拒绝局部变量（E0912）、`mut` 模块级绑定（E0916）以及非 `Sync` 的类型（E0602）。这样的状态活得与程序一样久，所以值和它的块可以去任何地方。 |
| `Allocator.from_raw(p)` | 指向任意状态（局部变量、字段）的裸指针 | 不检查。状态必须比它交出的每个块、以及该值的每个副本活得更久，并且在两者存在期间不能移动。 |

每个实现类型只有一张表，两个入口共用它，所以同一状态上的两个值是 `same` 的。

你的函数永远看不到所有者前缀：`std/allocator` 向你的 `alloc` 申请前缀
（`max(16, align)` 字节）加上调用方所需的字节，按 `max(16, align)` 对齐，并自己管理
前缀。由 `alloc` 参数放置的引用计数单元在所有者前面还多带 16 字节，记录单元的大小和
对齐供释放使用，所以它的前缀是 `max(32, align)` 字节。实现 `AllocOps` 需要处理裸指针，
所以其中的读取、写入和释放要写在 `unsafe(...)` 里；通过 `alloc` 参数*使用*分配器则不需要，
`Allocator.from` 也不需要。

分配器承诺它返回的每个块都是归它自己所有的有效内存，编译器不检查这一点。`AllocOps` 或
`GlobalAlloc` 的 `impl` 可以写在 `unsafe(...)` 里，即 `unsafe(impl(T, AllocOps(...)))`，
以此在代码中说明。

一个转发给全局分配器、状态为局部变量的计数分配器：

```yo
{ println } :: import("std/fmt");
{ AllocOps, GlobalAllocator } :: import("std/allocator");
{ memcpy } :: import("std/libc/string");

Point :: struct(x : i32, y : i32);
Counts :: struct(allocs : usize, frees : usize);

// 全局分配器的对齐分配族能满足任意对齐，释放时同样会被告知对齐。
impl(
  Counts,
  AllocOps(
    alloc : (fn(state : *Self, size : usize, align : usize) -> ?*void)({
      unsafe(state.*.allocs = (state.*.allocs + usize(1)));
      GlobalAllocator.aligned_alloc(align, size)
    }),
    realloc : (fn(state : *Self, ptr : ?*void, old_size : usize, new_size : usize, align : usize) -> ?*void)(
      match(
        GlobalAllocator.aligned_alloc(align, new_size),
        .Some(q) => {
          n := cond((old_size < new_size) => old_size, true => new_size);
          unsafe(memcpy(q, ptr.unwrap(), n));
          unsafe(GlobalAllocator.aligned_free(ptr, align));
          .Some(q)
        },
        .None => .None
      )
    ),
    free : (fn(state : *Self, ptr : ?*void, size : usize, align : usize) -> unit)({
      unsafe(state.*.frees = (state.*.frees + usize(1)));
      unsafe(GlobalAllocator.aligned_free(ptr, align));
    })
  )
);

main :: (fn() -> unit)({
  mut(counts) := Counts(allocs : usize(0), frees : usize(0));
  a := unsafe(Allocator.from_raw(addr_of(counts)));
  {
    p := Rc.new(Point(x : i32(3), y : i32(4)), alloc : .Some(a));
    println(`${p.*.x}`);
  };
  println(`allocs=${counts.allocs} frees=${counts.frees}`); // allocs=1 frees=1
});
export(main);
```

`counts` 一直活到 `main` 返回，而内层代码块已经先释放了 `p`，这正是 `from_raw` 的要求。
若状态声明在模块级（`COUNTS := …`，用原子计数器使类型成为 `Sync`），则改用
`Allocator.from(&COUNTS)`，由编译器检查。

## 底层 `Allocator` API

以下调用会交出或接收裸指针。在任何地方都可以持有指针；接收指针的调用
（`realloc`、`free`、`owner_of`）要写在 `unsafe(...)` 里：

| 调用                            | 作用                                                                 |
| ------------------------------- | -------------------------------------------------------------------- |
| `Allocator.global()`            | 把全局分配器作为 `Allocator` 值。                                    |
| `a.alloc(size, align)`          | 由 `a` 拥有的 `size` 字节，按 `align`（至少 16）对齐，或 `.None`；`align` 不是 2 的幂时也返回 `.None`。 |
| `Allocator.realloc(ptr, old_size, new_size, align)` | 通过拥有该块的分配器调整块的大小。               |
| `Allocator.free(ptr, size, align)` | 把块还给拥有它的分配器。`.None` 不做任何事。                      |
| `Allocator.owner_of(ptr)`       | 拥有该块的分配器。                                                   |
| `a.same(b)`                     | 两个值是否是同一个分配器。                                           |

`realloc` 和 `free` 通过所有者前缀找到分配器，所以不接收分配器参数；它们接收该块分配
时的大小和对齐，并转告给分配器。不要把不是来自 `Allocator.alloc`/`realloc` 的指针、
或与该块不符的大小或对齐传给它们，也不要用 `GlobalAllocator.free` 释放这样的块。

## 单一类型的对象池：`MemoryPool`

`std/heap/pool` 的 `MemoryPool(T)` 对应 Zig 的 `std.heap.MemoryPool`：为同一类型的值提供等大的槽位，每个元素不带头部。`create(v)` 把 `v` 移入一个空闲槽位，并以 `*T` 返回其地址；`destroy(p)` 原地丢弃该值并归还槽位，下一次 `create` 会复用它。两者都是 O(1)。元素是裸指针，所以 `destroy(p)` 和对元素的每次读取都要写在 `unsafe(...)` 里：

```yo
{ println } :: import("std/fmt");
{ AllocError } :: import("std/allocator");
{ MemoryPool } :: import("std/heap/pool");

Node :: struct(value : i64, next : ?*void);

two_nodes :: (fn() -> Result(unit, AllocError))({
  mut(pool) := try(MemoryPool(Node).bounded(usize(2)));
  a := try(pool.create(Node(value : i64(1), next : .None)));
  b := try(pool.create(Node(value : i64(2), next : .Some((*void)(a)))));
  full := pool.create(Node(value : i64(3), next : .None));
  println(`${full.is_err()} ${pool.live()}`); // true 2
  unsafe(pool.destroy(b));
  unsafe(pool.destroy(a));
  .Ok(())
});

main :: (fn() -> unit)({
  match(two_nodes(), .Ok(_) => (), .Err(_) => println("out of memory"));
});
export(main);
```

| 调用 | 作用 |
| --- | --- |
| `MemoryPool(T).new(alloc : .Some(a))` | 一个空池，按块从 `a` 增长（不传参数时为全局分配器）：首块 8 个槽位，之后每块使池容量翻倍。 |
| `MemoryPool(T).bounded(n, alloc : .Some(a))` | 恰好 `n` 个槽位的池，立即从 `a` 取得，永不增长。块分配被拒绝时为 `.Err(AllocError.OutOfMemory)`。 |
| `pool.create(v)` | 把 `v` 移入空闲槽位：`Result(*T, AllocError)`。有界池已满或后备分配器拒绝分配块时为 `.Err(AllocError.OutOfMemory)`，此时 `v` 被丢弃。 |
| `pool.destroy(p)` | 丢弃 `p` 处的值并释放其槽位。`p` 必须来自本池的 `create` 且尚未销毁。 |
| `pool.live()`、`pool.capacity()` | 已创建且未销毁的元素数；持有的槽位数（无论是否在用）。 |

- **槽位就是元素本身。** 槽位大小为 `size_of(T)` 字节，至少一个指针宽，因此相邻元素紧挨排列。空闲槽位存放空闲链表的链接。每个块带一个小头部及其分配器的所有者前缀。
- **元素先于池销毁。** 在仍有元素存活时丢弃池会 panic。丢弃池时，每个块都归还给后备分配器。移动池不会移动其中的元素。
- **单线程。** `create` 与 `destroy` 接收 `&mut self`。当 `T` 为 `Send` 时池也是 `Send`。
- **不是 `Allocator`。** 池没有 `allocator()` 方法，所以不能把 `Box` 或容器放置在其中。

## 来源 arena：`Arena`

`std/heap/bump` 的 `Arena` 是一个 bump arena，类似 Rust 的 `bumpalo`。
`alloc(v)` 把 `v` 复制到 arena 当前的块中，
返回一个 `&mut(T, arena)`：借用 arena 的引用。在它存活时调用 `reset` 是编译错误，而不是
panic；移动或丢弃 arena、把引用返回到拥有 arena 的栈帧之外也一样。分配只接收 `&self`，
所以多个引用可以同时存活：

```yo
{ Arena } :: import("std/heap/bump");
{ println } :: import("std/fmt");

Token :: struct(kind : u8, len : u32, prev : Option(&Self));

main :: (fn() -> unit)({
  mut(arena) := Arena.new(Allocator.global()); // 内存块来自全局分配器
  mut(round) := i32(0);
  while(round < i32(3), {
    mut(last) := Option(&Token).None;
    mut(i) := u32(0);
    while(i < u32(1000), {
      t := arena.alloc(Token(kind : u8(1), len : i, prev : last)); // 一个 `&mut(Token, arena)`
      last = .Some(&t.*);
      i = (i + u32(1));
    });
    println(`round ${round}: ${arena.capacity()} bytes of chunks`); // 每一轮都是 33280
    arena.reset(); // 所有 token 都已消失：在这一行之后使用 `last` 是 E0911
    round = (round + i32(1));
  });
});
export(main);
```

| 成员 | 作用 |
| --- | --- |
| `Arena.new(backing : Allocator) -> Self` | 一个空的 arena，从 `backing` 取得内存块。第一个值之前不会申请任何块。 |
| `alloc(self : &Self, v : T) -> &mut(T, self)` | 把 `v` 复制到 arena 中。`T` 必须是 `TrivialDrop`：不拥有 reset 需要释放的东西（没有 `Drop` 实现，内部没有 `Box`、`Rc`、`String` 或 `ArrayList`）；否则为 E0950。 |
| `alloc_list(self : &Self, n : usize, fill : T) -> &mut([T], self)` | `fill`（`T : Copy`）的 `n` 个副本，作为一段 arena 内存的切片。 |
| `alloc_dropping(self : &Self, v : T) -> &mut(T, self)` | 把 `v` 移入 arena 并记录其析构函数：`reset` 与丢弃 arena 时，在释放内存块之前，按从新到旧的顺序运行记录的析构函数。`T` 可以拥有任何东西，但必须是 `Escapable`（不持有借用：析构函数在调用返回之后才运行）。每个值占一条三字长的记录。 |
| `capacity(self : &Self) -> usize` | 所有内存块的字节数（含块头）。 |
| `reset(self : &mut Self)` | 运行记录的析构函数，回到空 arena，并保留一个与所有块总和一样大的块，因此同样大小的多轮循环最终只用一个块。 |

- **借用检查器管住 arena 的每个引用。** 在 `alloc` 返回的引用存活时 `reset`、移动或
  `drop(arena)` 是 E0911（`` `t` borrows `arena` with `&` and is still live ``）；持有者
  仍持有引用而 arena 自己的作用域结束，同样如此。把引用返回到拥有 arena 的栈帧之外是返回
  规则，E0912。值带入的引用（`arena.alloc(H(r : s.as_str()))`）由结果持有，所以结果存活时
  `s` 不能被写入；存进持有者的重新借用（`last = .Some(&a.*)`）会钉住 `a`（E0911）。经由句柄
  从 arena 值中复制出来的引用（`o := b.next`、`cell.get()`）在句柄最后一次使用之后同样借用
  arena。运行时不做任何检查。
- **没有块头，没有析构。** `alloc` 只是一次递增和一次复制，不计数。值之间可以相互指向，
  `reset` 与丢弃 arena 释放内存块时不遍历它们，环也一样。
- **内存块。** 第一个块 4096 字节；之后每块是最新块的 1.5 倍，或值所需的大小。块分配被
  拒绝时以内存不足 panic，与 `Box.new` 相同。丢弃 arena 时，所有内存块都归还给后备分配器。
- **不是 `Allocator`。** 没有 `allocator()`：`Box` 或容器应放置在 `ArenaAllocator` 中，
  它的误用在运行时 panic。
- **单线程。** arena 既不是 `Send` 也不是 `Sync`，因为其中的值可能是 `Rc`：把它移动到另一个
  线程是 E0602。每个线程用一个 arena。
- **已知缺口。** 在以 `&Arena` 接收 arena 的函数中绑定 `t := arena.alloc(v)` 是 E0951；
  请直接使用结果，或在拥有 arena 的栈帧中分配。

### `TrivialDrop`：`reset` 可以遗忘的值

`where(T <: TrivialDrop)` 是 `Arena.alloc` 的约束：它接受可以不运行析构函数就被遗忘的值。这个标记由类型推导，
从不手写实现：

- 普通值、裸指针和引用是 `TrivialDrop`，由这样的部分组成的结构体、元组或枚举也是；
- `Box`、`Rc`、`Arc`、`String`、集合、带 `Drop` 实现的类型，以及任何持有它们的类型都不是。尚未确定的闭包类型
  （裸的 `Impl(...)`）也不是。

把 `T` 绑定到其他类型的调用是 E0950。

```yo
arena_alloc :: (fn(generic(T : Type), v : T, where(T <: TrivialDrop)) -> T)(v);
main :: (fn() -> unit)({
  _n := arena_alloc(i32(1)); // i32 不拥有任何东西
});
export(main);
```

### 编写自己的 arena：`&self` 方法返回 `&mut`

`Arena.alloc` 接受 `&self` 而返回 `&mut`，这样一次分配不会冻结 arena 而妨碍下一次。当 `&` 参数 `p` 的类型在自身存储中
含有 `UnsafeCell` 时，`&mut(T, p)` 结果可以指出 `p`；否则在定义处就是 E0951。

```yo ignore
Slots :: struct(a : i32, b : i32);
Bump :: struct(_s : UnsafeCell(Slots));
impl(
  Bump,
  alloc_a : (fn(self : &Self, v : i32) -> &mut(i32, self))({
    s := self._s.get();
    unsafe(s.*.a = v);
    &mut s.*.a
  })
);
// p := arena.alloc_a(i32(1)); q := arena.alloc_b(i32(2)); both live and written;
// arena.reset() while p is live is E0911.
```

在调用处：

- 结果在 arena 上保留的借用是共享的，因此两个结果与对 arena 的读取可以共存。在某个结果存活时调用 `&mut self` 方法、
  移动或丢弃 arena 是 E0911。
- 结果还持有其他实参所持有的东西，因为该方法可能存下它们：`h := arena.alloc(H(r : s.as_str()))` 在 `h` 存活期间
  冻结 `s`。临时值实参会被拒绝；函数返回借用了自己局部变量的 `arena.alloc(…)` 是 E0912。

其余由该方法在其 unsafe 代码中保证：任何两个结果都不是同一位置；该位置只持有调用的实参所携带的东西；调用返回后 arena
不再读取它，除非是为 `Escapable` 值运行析构函数。

## 调试：泄漏报告

`yo test --allocator debug` 是泄漏检查：每个测试二进制的块都被跟踪，测试体返回时若仍有
没有任何模块全局变量到达的块，该测试失败（`live at exit: N blocks / M bytes`）。在程序
中，声明带 `report_at_exit : true` 的 `Debug` 或 `Tlsf`，退出报告会统计退出时仍然存活
的块，包括用户分配器从全局分配器取得的块。测试文件也可以声明它们。在全局分配器前面放一个
计数分配器，可以看出块来自哪个子系统。

## 开销

不带 `alloc` 参数的创建（`dyn` 的 box、`io.async` 任务）不为放置付出任何代价：
它直接从全局分配器分配，没有需要检查的线程局部变量。容器大小不变，因为
分配器存放在缓冲区的前缀里，而不是新增的字段。

只有被放置的块才为所有者付出空间。全局 `Box` 单元就是载荷本身，与 Rust 一样，零大小的
载荷不分配任何内存；被放置的 `Box` 单元在载荷前带 16 字节的所有者前缀，句柄用指针的第 0
位标明它是被放置的。被放置的 `Rc`/`Arc` 单元的前缀是 32 字节（所有者和单元的尺寸记录），
被放置的容器缓冲区的前缀是 16 字节。

## 限制

- **两种 arena。** `ArenaAllocator`（[std 的分配器](#std-的分配器stdheap)）是一个误用时 panic 的 `Allocator`；来源 `Arena`（[来源 arena](#来源-arenaarena)）不是 `Allocator`，它的误用是编译错误。
- **超对齐的类型。** `Allocator.alloc`、容器和 `Box.new` 会按载荷的对齐申请，所以分配器
  可以满足任意 2 的幂的对齐，对齐超过 16 的类型的全局 `Box` 由对齐分配族提供。全局的
  `Rc`/`Arc` 单元只按 16 对齐，所以这种类型的 `Rc` 或 `Arc` 必须被放置。没有 Yo
  类型的对齐超过 16；`extern` C 类型可能超过。
