# 共享所有权

多数值只有一个所有者，其他代码借用它（[OWNERSHIP_AND_BORROWING.md](./OWNERSHIP_AND_BORROWING.md)）。
本页讲另外一种：由多个所有者共同保持存活的值，以及这些所有者怎样写入它。在单个线程内用 `Rc(T)`，值需要改变时
里面再放一个 `RefCell(T)` 或 `Cell(T)`。线程之间的同一件事见 [ARC.md](./ARC.md)，不拥有值的句柄见
[WEAK.md](./WEAK.md)。

## 选择值、借用还是共享单元

持有状态的类型是什么形态，由两个问题决定：

1. 构造之后它会被写入吗？
2. 是否有两个所有者需要它，而且说不准谁活得更久？

| 会被写入？ | 两个所有者？ | 形态 |
| --- | --- | --- |
| 否 | 否 | 普通 `struct`，按 `&` 传入、按值返回 |
| 是 | 否 | 一个有所有者的值，写入处借出 `&mut`，读取处借出 `&` |
| 否 | 是 | `Rc(S)` |
| 是 | 是 | `Rc(RefCell(S))` |

每个节点只有一个父节点的树不需要共享：它的节点是 `Box`（[`Box`](./OWNERSHIP_AND_BORROWING.md#box)）。
很大的值也不需要共享：把它借出即可。

std 自己的类型遵循这张表，它们的每个方法只有一种形态：

- 构建器消耗自身并返回：`Command.new(p).arg(a).arg(b)`，或在 `mut(cmd)` 绑定上写 `cmd = cmd.arg(a);`。
- 修改器借出：`mut(u) := Url.parse(&s).unwrap(); u.set_path(&p);`。
- 终结方法消耗自身：哈希器用 `update` 喂入数据，用 `finish(self)` 结束，所以第二次 `finish` 是 E0901。

## `Rc(T)`：单个线程上的多个所有者

`Rc.new(v)` 把 `v` 移入一个堆单元，这个单元对自己的句柄计数。`Rc.clone(&h)` 产生指向同一单元的第二个句柄。
最后一个句柄消失时，值被丢弃，单元被释放。

```yo
{ println } :: import("std/fmt");

Fd :: struct(n : i32);
impl(Fd, Drop(drop : (fn(self : &mut Self) -> unit)(println(`close ${self.n}`))));

main :: (fn() -> unit)({
  a := Rc.new(Fd(n : i32(3))); // 一个句柄
  b := Rc.clone(&a); // 两个句柄，一个 Fd
  drop(a); // 剩一个句柄：什么都不会关闭
  println(`still open: ${b.*.n}`);
}); // 打印 "close 3"：最后一个句柄消失了
export(main);
```

- **第二个句柄要写出来。** 句柄就是新的所有者，所以共享发生在哪里一眼可见。`b := a` 移动句柄，之后再用 `a` 是
  E0901。`h.clone()` 与 `Rc.clone(&h)` 是同一个调用。复制值本身写作 `Rc.new(h.*.clone())`。
- **只读取的函数**接受 `&T`（传 `&h.*`）或 `&Rc(T)`，两者都不改变计数。要把值留下的函数按值接受 `Rc(T)`。
- **持有句柄的值**（结构体字段、`Option(Rc(T))`）用 `.clone()` 复制，它会克隆里面的句柄。
- **闭包**在捕获列表里取得自己的句柄：`{ h : Rc.clone(&h) }() => …`。
- **句柄的列表**用 `xs(i).*` 原地读取，或用 `xs.get(i).cloned()` 克隆。`h := xs(i)` 会不声不响地复制一个句柄，
  所以是 E0901。
- **载荷拥有它所持有的东西。** 持有引用的类型不被接受（E0909）。
- **只属于一个线程。** `Rc` 永远不是 `Send`，所以它的计数不需要原子操作。把它移入线程是 E0602：请用
  [`Arc`](./ARC.md)。

`h.*` 就是载荷：`h.*.n` 读取字段，`h.*.m()` 调用方法。单独的 `.` 只读取句柄自身的成员，`h.n` 是 E0623，它的帮助
会写出 `h.*.n`。`h.as_ref()` 把载荷借出为 `&T`，模式用 `Rc(p)` 穿过句柄。

句柄的比较、排序、哈希和打印都按载荷进行（[TRAITS.md](./TRAITS.md#解引用)）。`a == b` 问的是两个值是否相等，
`Rc.ptr_eq(&a, &b)` 问的是两个句柄是否指向同一个单元。

`Rc.new(v)` 从 `v` 得出类型。`v` 说明不了类型时（例如 `.None`），把类型写出来：`Rc(T).new(...)`。
闭包要先绑定到一个写明函数类型的名字：`(f : Impl(Fn() -> i32)) = (() => 3); h := Rc.new(f);`。
`Rc.new(v, alloc : .Some(a))` 把单元放在分配器 `a` 中（[EXPLICIT_ALLOCATORS.md](./EXPLICIT_ALLOCATORS.md)）。
`dyn(Rc.new(v))` 是 `Rc(Dyn(Trait))`，即有多个所有者的一个 trait 对象（[TRAIT_OBJECTS.md](./TRAIT_OBJECTS.md)）。

### 读取计数

`Rc.strong_count(&h)` 是指向该单元的 `Rc` 句柄数，`Rc.weak_count(&h)` 是 `Weak` 句柄数。请在测试里使用它们，
不要让程序逻辑依赖它们：对句柄背后某处的局部借用（`r := &h.*.x`）在存活期间也让单元保持存活，并且算作一个句柄。

```yo
{ assert } :: import("std/assert");

main :: (fn() -> unit)({
  a := Rc.new(i32(42));
  b := Rc.clone(&a);
  assert(Rc.strong_count(&b) == usize(2), "two handles, one cell");
  assert((a == b) && Rc.ptr_eq(&a, &b), "equal, and the same cell");
});
export(main);
```

这些函数通过类型调用，所以载荷自己的同名方法仍可写作 `h.*.strong_count()`。

## 写入共享的值

其他句柄可能正在读取载荷，所以通过任何一个句柄都只能读。写入，例如 `h.*.n = v`、`h.*.items.push(v)` 或
`bump(&mut h.*.n)`，是 E0919。把值放进下面两种单元之一，写入就会受到检查：

| `Rc` 里面放 | 访问方式 | 两次访问冲突时 |
| --- | --- | --- |
| `RefCell(T)` | 把值借给闭包，`&T` 或 `&mut T` | panic |
| `Cell(T)`，用于 `Copy` 类型 | 把值复制进来、复制出去 | 不可能冲突 |

两者都不分配内存，也都不是非要 `Rc` 不可：放在普通结构体里同样可用，这时可以通过 `&` 借用写入。两者在 `T` 是
`Send` 时都是 `Send`，但永远不是 `Sync`，所以 `Arc` 都不接受：线程之间请用 `Mutex(T)` 或原子类型
（[THREAD_SAFETY.md](./THREAD_SAFETY.md)）。

### `RefCell(T)`

```yo
{ assert } :: import("std/assert");
{ ArrayList } :: import("std/collections/array-list");
{ RefCell } :: import("std/sync/refcell");

main :: (fn() -> unit)({
  log := Rc.new(RefCell(ArrayList(i32)).new(ArrayList(i32).new()));
  other := Rc.clone(&log); // 指向同一个列表的第二个句柄
  other.*.with_mut(xs => {
    xs.push(i32(7)); // xs : &mut ArrayList(i32)
  });
  assert(log.*.with(xs => xs.len()) == usize(1), "seen through the first handle");
});
export(main);
```

| 方法 | 作用 |
| --- | --- |
| `with(v => …)` | 借出 `v : &T`，返回闭包的结果；可以有多个同时运行 |
| `with_mut(v => …)` | 借出 `v : &mut T`；只能单独运行 |
| `replace(v)`、`take()` | 存入 `v` 或 `T` 的默认值，返回旧值 |
| `replace_with(v => …)` | 存入闭包根据 `v : &T` 算出的值，返回旧值；只能单独运行 |
| `into_inner()` | 消耗这个单元，返回其中的值 |

在别的访问进行期间调用 `with_mut`，或在 `with_mut` 进行期间做任何访问，都会终止程序：
`RefCell.with_mut: the value is already borrowed`。所以闭包要短，也不要在里面调用可能碰到同一个单元的代码。

### `Cell(T)`

计数器或标志适合用这个更轻的单元。它从不借出其中的值，所以不可能冲突。

```yo
{ assert } :: import("std/assert");
{ Cell } :: import("std/sync/cell");

main :: (fn() -> unit)({
  hits := Rc.new(Cell(i32).new(i32(0)));
  other := Rc.clone(&hits);
  other.*.set(other.*.get() + i32(1));
  assert(hits.*.get() == i32(1), "seen through the first handle");
});
export(main);
```

`get()` 和 `set(v)` 把值复制出来、复制进去。`replace(v)` 和 `take()` 返回旧值。

### 只有一个句柄时：`get_mut`、`make_mut`、`try_unwrap`

只有一个句柄时不会打扰任何人，不需要单元也能写入载荷或取出载荷：

- **`Rc.get_mut(&mut h)`**：没有其他 `Rc` 或 `Weak` 指向该单元时是 `.Some(&mut T)`，否则是 `.None`。
- **`Rc.make_mut(&mut h)`** 总是得到 `&mut T`（`T <: Clone`）。单元被共享时，`h` 先移到一个新单元，里面是载荷的
  克隆，所用的分配器不变，所以其他句柄永远看不到这次写入：这就是写时复制。
- **`Rc.try_unwrap(h)`** 消耗句柄。`h` 是唯一的 `Rc` 时得到 `.Ok(value)`，否则得到 `.Err(h)`，即原来的句柄。

```yo
{ assert } :: import("std/assert");

Point :: struct(x : i32, y : i32);
derive(Point, Copy, Clone);

main :: (fn() -> unit)({
  a := Rc.new(Point(x : i32(1), y : i32(2)));
  mut(b) := Rc.clone(&a);
  Rc.make_mut(&mut b).x = i32(10); // b 得到自己的单元
  assert((a.*.x == i32(1)) && (b.*.x == i32(10)), "a is unchanged");
  match(
    Rc.get_mut(&mut b), // 现在 b 是唯一的句柄
    .Some(p) => {
      p.y = i32(20); // 原地写入
    },
    .None => ()
  );
  assert(b.*.y == i32(20), "no clone was needed");
  match(Rc.try_unwrap(b), .Ok(p) => assert(p.x == i32(10), "the value itself"), .Err(_) => ());
});
export(main);
```

## 共享文件、套接字或其他资源

std 的资源是只能移动的值（[OWNERSHIP_AND_BORROWING.md](./OWNERSHIP_AND_BORROWING.md#只能移动的值与资源)），它们的
方法接受 `self : &Self`，所以共享一个资源不需要 `RefCell`：

- 在单个线程内，`Rc.new(f)` 是 `Rc(File)`，每个句柄都通向同一个文件：`h.*.read_to_string(&mut s, io)`。文件随
  最后一个句柄关闭。
- 在线程之间是 `Arc(Mutex(TcpStream))`。`Watcher`、`TlsStream` 和 `HttpClient` 不是 `Send`，留在自己的线程上。
- 如果一个类型的所有克隆都要通向同一个资源，就把资源存为 `Rc` 字段。`HttpServer` 就是这样：它的 `serve` future
  拥有服务器的一个克隆，另一个克隆调用 `stop`。

## 环

`Rc` 句柄组成的环永远不会被释放，因为每个单元都让下一个单元保持存活，中间经过 `Box` 或 `RefCell` 也一样。
让回边成为 `Weak` 句柄即可：见 [WEAK.md](./WEAK.md)。

## 从裸指针得到句柄

不安全代码如果通过裸指针持有某个单元的一个计数，可以用 `unsafe(Rc.from_raw(p))` 把它变回句柄，`Arc` 则用
`Arc.from_raw(p)`。`p : *T` 是载荷的地址，句柄接管这个计数。
