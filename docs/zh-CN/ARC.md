# `Arc(T)`：线程之间的共享

`Arc(T)` 是指向堆上某个值的句柄，多个线程共同让这个值保持存活。它就是线程之间的 [`Rc(T)`](./SHARED_OWNERSHIP.md)：
调用方式相同，只是计数是原子的。本页说明哪些东西可以这样共享、共享的状态怎样写入，以及它与 `Rc` 有什么不同。
`Arc` 在 prelude 中，不需要导入。

```yo
{ assert } :: import("std/assert");
{ Thread } :: import("std/thread");

main :: (fn() -> unit)({
  limits := Arc.new(Array(i32, 3)(10, 20, 30));
  t := Thread(i32).spawn({ limits : Arc.clone(&limits) }(io : Io) => (limits.*(0) + limits.*(2)));
  assert(limits.*(1) == i32(20), "this thread reads the same array");
  assert(t.join() == i32(40), "and so did the other one");
});
export(main);
```

闭包在捕获列表里取得自己的句柄，本线程保留第一个。最后一个句柄消失时数组被丢弃，不论那发生在哪个线程上。

## `Arc` 可以放什么

`Arc(T)` 要求 `T <: (Send, Sync)`（[THREAD_SAFETY.md](./THREAD_SAFETY.md)），缺少其中任何一个的类型都会被拒绝：

- 要求 `Sync`，因为每个句柄都从自己的线程读取载荷。
- 要求 `Send`，因为最后一个句柄可能在任何线程上消失，载荷的 `Drop` 就在那里运行。

与 `Rc` 一样，载荷不能持有引用（E0909）。`Arc(T)` 自身是 `Send` 和 `Sync`，所以它可以被线程捕获、通过 `Channel`
发送，也可以存进另一个 `Arc`。

`Rc`、`Weak`、`RefCell` 和 `Cell` 只供单个线程使用，永远不是 `Sync`，所以 `Arc` 不接受它们，也不接受包含它们的
类型。是 `Send` 但不是 `Sync` 的类型要放进 `Arc(Mutex(T))`：锁每次只放一个线程进去。

闭包按它的值判断：它捕获的东西和它的代码触及的东西都必须是 `Send` 和 `Sync`。对具名函数写 `Arc.new(f)` 是 E0602，
所以请把函数包在闭包里：`(g : Impl(Fn() -> i32)) = (() => f()); a := Arc.new(g);`。

## 共享会被写入的状态

`Arc` 的载荷通过句柄只能读取，写入是 E0919。把状态放在锁后面或放进原子类型（[PARALLELISM.md](./PARALLELISM.md)），
再共享它：

```yo
{ assert } :: import("std/assert");
{ ArrayList } :: import("std/collections/array-list");
{ Mutex } :: import("std/sync/mutex");
{ Thread } :: import("std/thread");

main :: (fn() -> unit)({
  log := Arc.new(Mutex(ArrayList(i32)).new(ArrayList(i32).new()));
  t := Thread(unit).spawn({ log : Arc.clone(&log) }(io : Io) => {
    log.*.with_lock(xs => {
      xs.push(i32(1)); // xs : &mut ArrayList(i32)，在持有锁期间有效
    });
  });
  t.join();
  assert(log.*.with_lock(xs => xs.len()) == usize(1), "pushed on the other thread");
});
export(main);
```

`Mutex(T)`、`RwLock(T)`、`Atomic*` 类型以及 `std/sync` 的其他类型是值，不是句柄：复制它们是 E0901，线程通过 `Arc`
共享它们。`Channel(T)` 是例外：它本身已经持有队列的 `Arc`，`ch.clone()` 是指向该队列的另一个句柄。

| 你想要 | 使用 |
| --- | --- |
| 多个线程读取一个值 | `Arc(T)` |
| 多个线程写入共享状态 | `Arc(Mutex(T))`、`Arc(RwLock(T))`、原子类型的 `Arc` |
| 把值交给另一个线程 | 不用 `Arc`：把它移入线程的闭包，或通过 `Channel` 发送 |
| 让辅助线程借用本函数的数据 | 不用 `Arc`：`thread_scope`（[PARALLELISM.md](./PARALLELISM.md)） |

## 句柄

`Arc` 的用法与 `Rc` 相同，下面每一项的说明都在 [SHARED_OWNERSHIP.md](./SHARED_OWNERSHIP.md#rct单个线程上的多个所有者)：

- `Arc.clone(&a)` 是第二个句柄；移动之后再使用句柄是 E0901。
- `a.*` 是载荷，`a.as_ref()` 把它借出，`a.field` 是 E0623。
- `==`、`cmp`、哈希和 `${a}` 都使用载荷；`Arc.ptr_eq(&a, &b)` 问两个句柄是否指向同一个单元。
- `Arc.new(v, alloc : .Some(x))` 把单元放在分配器 `x` 中；不论最后一个句柄在哪个线程上消失，单元都还给 `x`。
- `Arc.strong_count(&a)` 和 `Arc.weak_count(&a)` 是原子读取。你看到结果之前，别的线程可能已经改变了计数。

克隆或丢弃一个 `Arc` 是原子操作，开销比 `Rc` 的普通加一大。通过句柄读取的开销与 `Rc` 相同。

## 取出载荷与写时复制

`Arc.try_unwrap`、`Arc.get_mut` 和 `Arc.make_mut` 就是 `Rc` 的那三个函数
（[见这里](./SHARED_OWNERSHIP.md#只有一个句柄时get_mutmake_muttry_unwrap)），只是这里的“唯一”是对所有线程而言。每个函数都
用一个原子步骤作出判断。另一个线程上的 `ArcWeak.upgrade` 要么发生在这一步之前，此时单元算作共享；要么发现载荷已被
取走，得到 `.None`。

```yo
{ assert } :: import("std/assert");

main :: (fn() -> unit)({
  a := Arc.new(i32(1));
  mut(b) := Arc.clone(&a);
  Arc.make_mut(&mut b) = i32(2); // b 得到自己的单元
  assert((a.* == i32(1)) && (b.* == i32(2)), "a is unchanged");
});
export(main);
```

## 环

如果载荷直接或通过 `Mutex` 持有指回自己单元的 `Arc`，它就永远不会被释放
（[MEMORY_SAFETY.md](./MEMORY_SAFETY.md#引用环会泄漏)）。对下面的 `Node`，两个节点互相指向时 `Arc(Mutex(Node))` 就会泄漏：

```yo
{ Mutex } :: import("std/sync/mutex");

Node :: struct(id : i32, peer : Option(Arc(Mutex(Self))));
```

让回边成为 `ArcWeak`，即 `peer : ArcWeak(Mutex(Self))`，用 `Arc.downgrade(&b)` 填入
（[WEAK.md](./WEAK.md#arcweakt线程安全的形式)）；或者在丢弃外部最后一个句柄之前，在锁内清除这条边。`yo test` 会让
泄漏的测试失败，退出时输出报告的堆会统计仍然存活的块
（[EXPLICIT_ALLOCATORS.md](./EXPLICIT_ALLOCATORS.md#调试泄漏报告)）。
